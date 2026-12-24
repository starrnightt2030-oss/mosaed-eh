import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'models.dart';

/// All stored data. Notifies its listeners after every change.
class Repo extends ChangeNotifier {
  Repo._(this.db, this.imagesDir);
  final Database db;
  final Directory imagesDir;

  static const tables = [
    'groups',
    'contacts',
    'templates',
    'campaigns',
    'recipients',
    'blocklist',
    'settings',
    'phonebook',
  ];

  static Future<Repo> open(
    DatabaseFactory factory,
    String dbPath,
    Directory imagesDir,
  ) async {
    await imagesDir.create(recursive: true);
    final db = await factory.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(
        version: 2,
        onConfigure: (d) => d.execute('PRAGMA foreign_keys = ON'),
        onCreate: (d, _) async {
          for (final s in _schema) {
            await d.execute(s);
          }
        },
        onUpgrade: (d, from, _) async {
          if (from < 2) await d.execute(_phonebook);
        },
      ),
    );
    return Repo._(db, imagesDir);
  }

  /// Numbers in the phone's contacts. A null name means that the user had it
  /// there before, so the app never removes it.
  static const _phonebook =
      'CREATE TABLE phonebook(phone TEXT PRIMARY KEY, name TEXT, saved_at INTEGER NOT NULL)';

  static const _schema = [
    'CREATE TABLE groups(id INTEGER PRIMARY KEY, name TEXT NOT NULL, created_at INTEGER NOT NULL)',
    'CREATE TABLE contacts(id INTEGER PRIMARY KEY, group_id INTEGER NOT NULL REFERENCES groups(id) ON DELETE CASCADE, phone TEXT NOT NULL, iso TEXT, UNIQUE(group_id, phone))',
    'CREATE TABLE templates(id INTEGER PRIMARY KEY, title TEXT NOT NULL, body TEXT NOT NULL, image TEXT)',
    'CREATE TABLE campaigns(id INTEGER PRIMARY KEY, group_id INTEGER NOT NULL REFERENCES groups(id) ON DELETE CASCADE, body TEXT NOT NULL, image TEXT, created_at INTEGER NOT NULL, finished_at INTEGER)',
    'CREATE TABLE recipients(id INTEGER PRIMARY KEY, campaign_id INTEGER NOT NULL REFERENCES campaigns(id) ON DELETE CASCADE, phone TEXT NOT NULL, iso TEXT, status TEXT NOT NULL, updated_at INTEGER, UNIQUE(campaign_id, phone))',
    'CREATE TABLE blocklist(phone TEXT PRIMARY KEY)',
    'CREATE TABLE settings(key TEXT PRIMARY KEY, value TEXT NOT NULL)',
    _phonebook,
  ];

  /// Still to be handled. Numbers blocked before their turn no longer count.
  static const _waiting =
      "r.status IN ('pending', 'opened') "
      'AND r.phone NOT IN (SELECT phone FROM blocklist)';

  static int get _now => DateTime.now().millisecondsSinceEpoch;

  // Groups

  Future<List<Group>> groups() async => [
    for (final r in await db.rawQuery('''
SELECT g.*, (SELECT COUNT(*) FROM contacts c WHERE c.group_id = g.id) contacts,
  (SELECT id FROM campaigns a WHERE a.group_id = g.id AND a.finished_at IS NULL) active_id,
  (SELECT COUNT(*) FROM campaigns d WHERE d.group_id = g.id AND d.finished_at IS NOT NULL) done_count,
  (SELECT MAX(finished_at) FROM campaigns l WHERE l.group_id = g.id) last_done,
  (SELECT COUNT(*) FROM recipients r JOIN campaigns k ON k.id = r.campaign_id
    WHERE k.group_id = g.id AND k.finished_at IS NULL AND $_waiting) active_left
FROM groups g ORDER BY g.created_at DESC, g.id DESC'''))
      Group.fromRow(r),
  ];

  Future<Group?> group(int id) async =>
      (await groups()).where((g) => g.id == id).firstOrNull;

  Future<int> addGroup(String name) async {
    final id = await db.insert('groups', {'name': name, 'created_at': _now});
    notifyListeners();
    return id;
  }

  Future<void> renameGroup(int id, String name) async {
    await db.update('groups', {'name': name}, where: 'id = ?', whereArgs: [id]);
    notifyListeners();
  }

  Future<void> deleteGroup(int id) async {
    await db.delete('groups', where: 'id = ?', whereArgs: [id]);
    await _dropUnusedImages();
    notifyListeners();
  }

  // Contacts

  Future<List<Contact>> contacts(int groupId) async => [
    for (final r in await db.rawQuery(
      'SELECT c.*, EXISTS(SELECT 1 FROM blocklist b WHERE b.phone = c.phone) blocked, '
      'p.name saved_as, p.phone IS NOT NULL in_phone '
      'FROM contacts c LEFT JOIN phonebook p ON p.phone = c.phone '
      'WHERE group_id = ? ORDER BY id',
      [groupId],
    ))
      Contact.fromRow(r),
  ];

  /// Returns how many were new to the group.
  Future<int> addContacts(int groupId, Map<String, String?> phones) async {
    var added = 0;
    await db.transaction((t) async {
      for (final e in phones.entries) {
        final n = await t.rawInsert(
          'INSERT OR IGNORE INTO contacts(group_id, phone, iso) SELECT ?, ?, ? '
          'WHERE NOT EXISTS (SELECT 1 FROM contacts WHERE group_id = ? AND phone = ?)',
          [groupId, e.key, e.value, groupId, e.key],
        );
        if (n > 0) added++;
      }
    });
    notifyListeners();
    return added;
  }

  Future<void> deleteContact(int id) async {
    await db.delete('contacts', where: 'id = ?', whereArgs: [id]);
    notifyListeners();
  }

  // Numbers saved to the phone's contacts

  /// Phone to name, for those that this app added.
  Future<Map<String, String>> savedNames() async => {
    for (final r in await db.query(
      'phonebook',
      where: 'name IS NOT NULL',
      orderBy: 'name',
    ))
      r['phone'] as String: r['name'] as String,
  };

  /// Names for [phones] made of [alias] and a number that follows on from the
  /// ones already used with it.
  Future<Map<String, String>> aliasNames(
    String alias,
    Iterable<String> phones,
  ) async {
    final used = RegExp('^${RegExp.escape(alias)} (\\d+)\$');
    var last = 0;
    for (final name in (await savedNames()).values) {
      final n = int.tryParse(used.firstMatch(name)?[1] ?? '') ?? 0;
      if (n > last) last = n;
    }
    return {
      for (final (i, p) in phones.indexed)
        p: '$alias ${'${last + i + 1}'.padLeft(3, '0')}',
    };
  }

  /// A null name marks one that the user had there before.
  Future<void> addToPhonebook(Map<String, String?> names) async {
    final batch = db.batch();
    for (final e in names.entries) {
      batch.insert('phonebook', {
        'phone': e.key,
        'name': e.value,
        'saved_at': _now,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    }
    await batch.commit(noResult: true);
    notifyListeners();
  }

  Future<void> dropFromPhonebook(Iterable<String> phones) async {
    final batch = db.batch();
    for (final p in phones) {
      batch.delete('phonebook', where: 'phone = ?', whereArgs: [p]);
    }
    await batch.commit(noResult: true);
    notifyListeners();
  }

  // Do-not-message list

  Future<List<String>> blocklist() async => [
    for (final r in await db.query('blocklist', orderBy: 'phone'))
      r['phone'] as String,
  ];

  Future<void> setBlocked(String phone, bool blocked) async {
    if (blocked) {
      await db.insert('blocklist', {
        'phone': phone,
      }, conflictAlgorithm: ConflictAlgorithm.ignore);
    } else {
      await db.delete('blocklist', where: 'phone = ?', whereArgs: [phone]);
    }
    notifyListeners();
  }

  // Saved texts

  Future<List<Template>> templates() async => [
    for (final r in await db.query('templates', orderBy: 'id DESC'))
      Template.fromRow(r),
  ];

  Future<void> saveTemplate({
    int? id,
    required String title,
    required String body,
    String? image,
  }) async {
    final row = {'title': title, 'body': body, 'image': image};
    if (id == null) {
      await db.insert('templates', row);
    } else {
      await db.update('templates', row, where: 'id = ?', whereArgs: [id]);
    }
    await _dropUnusedImages();
    notifyListeners();
  }

  Future<void> deleteTemplate(int id) async {
    await db.delete('templates', where: 'id = ?', whereArgs: [id]);
    await _dropUnusedImages();
    notifyListeners();
  }

  // Campaigns

  /// Starts a campaign for everyone in the group who is not on the
  /// do-not-message list. A group has at most one running campaign.
  Future<int> startCampaign(int groupId, String body, String? image) async {
    final id = await db.transaction((t) async {
      final running = await t.query(
        'campaigns',
        where: 'group_id = ? AND finished_at IS NULL',
        whereArgs: [groupId],
      );
      if (running.isNotEmpty) throw StateError('campaign already running');
      final id = await t.insert('campaigns', {
        'group_id': groupId,
        'body': body,
        'image': image,
        'created_at': _now,
      });
      final n = await t.rawUpdate(
        'INSERT INTO recipients(campaign_id, phone, iso, status) '
        "SELECT ?, phone, iso, 'pending' FROM contacts WHERE group_id = ? "
        'AND phone NOT IN (SELECT phone FROM blocklist) ORDER BY id',
        [id, groupId],
      );
      if (n == 0) throw StateError('no recipients');
      return id;
    });
    notifyListeners();
    return id;
  }

  Future<Campaign?> campaign(int id) async {
    final r = await db.query('campaigns', where: 'id = ?', whereArgs: [id]);
    return r.isEmpty ? null : Campaign.fromRow(r.first);
  }

  Future<List<Campaign>> campaigns(int groupId) async => [
    for (final r in await db.query(
      'campaigns',
      where: 'group_id = ?',
      whereArgs: [groupId],
      orderBy: 'id DESC',
    ))
      Campaign.fromRow(r),
  ];

  /// Every campaign, running ones first, then the latest.
  Future<List<CampaignSummary>> summaries() async => [
    for (final r in await db.rawQuery('''
SELECT c.*, g.name group_name,
  COALESCE(SUM(r.status = 'sent'), 0) sent,
  COALESCE(SUM(r.status = 'delivered'), 0) delivered,
  COALESCE(SUM(r.status = 'failed'), 0) failed,
  COALESCE(SUM(r.status IN ('sent', 'delivered', 'failed') OR ($_waiting)), 0) total
FROM campaigns c JOIN groups g ON g.id = c.group_id
  LEFT JOIN recipients r ON r.campaign_id = c.id
GROUP BY c.id ORDER BY c.finished_at IS NOT NULL, c.id DESC'''))
      CampaignSummary.fromRow(r),
  ];

  Future<CampaignSummary?> summary(int id) async =>
      (await summaries()).where((s) => s.campaign.id == id).firstOrNull;

  Future<List<Recipient>> recipients(int campaignId) async => [
    for (final r in await db.rawQuery(
      'SELECT r.*, EXISTS(SELECT 1 FROM blocklist b WHERE b.phone = r.phone) blocked, '
      'p.name saved_as '
      'FROM recipients r LEFT JOIN phonebook p ON p.phone = r.phone '
      'WHERE campaign_id = ? ORDER BY id',
      [campaignId],
    ))
      Recipient.fromRow(r),
  ];

  Future<void> setStatus(int recipientId, SendStatus status) async {
    await db.update(
      'recipients',
      {'status': status.name, 'updated_at': _now},
      where: 'id = ?',
      whereArgs: [recipientId],
    );
    notifyListeners();
  }

  Future<void> finishCampaign(int id) async {
    await db.update(
      'campaigns',
      {'finished_at': _now},
      where: 'id = ?',
      whereArgs: [id],
    );
    notifyListeners();
  }

  // Settings

  Future<String?> setting(String key) async {
    final r = await db.query('settings', where: 'key = ?', whereArgs: [key]);
    return r.isEmpty ? null : r.first['value'] as String;
  }

  Future<void> setSetting(String key, String value) async {
    await db.insert('settings', {
      'key': key,
      'value': value,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
    notifyListeners();
  }

  // Images: rows hold only the file name, so a backup works on any phone.

  File imageFile(String name) => File(p.join(imagesDir.path, p.basename(name)));

  Future<String> importImage(String path) async {
    final ext = p.extension(path).toLowerCase();
    final name =
        '${DateTime.now().microsecondsSinceEpoch}${ext.isEmpty ? '.jpg' : ext}';
    await File(path).copy(imageFile(name).path);
    return name;
  }

  Future<Set<String>> usedImages() async => {
    for (final t in ['templates', 'campaigns'])
      for (final r in await db.query(t, columns: ['image']))
        if (r['image'] != null) r['image'] as String,
  };

  Future<void> _dropUnusedImages() async {
    final used = await usedImages();
    final hourAgo = DateTime.now().subtract(const Duration(hours: 1));
    await for (final f in imagesDir.list()) {
      // A fresh file may belong to a form that is still open.
      if (f is File &&
          !used.contains(p.basename(f.path)) &&
          (await f.lastModified()).isBefore(hourAgo)) {
        await f.delete();
      }
    }
  }

  // Backup

  Future<Map<String, List<Map<String, Object?>>>> dump() async => {
    for (final t in tables) t: await db.query(t),
  };

  /// Replaces everything with the backup, or changes nothing if it is bad.
  Future<void> restore(Map<String, dynamic> data) async {
    await db.transaction((t) async {
      for (final name in tables.reversed) {
        await t.delete(name);
      }
      for (final name in tables) {
        // Backups made before version 1.1 have no phonebook.
        final rows = name == 'phonebook' ? data[name] ?? [] : data[name];
        for (final row in rows as List) {
          await t.insert(name, Map<String, Object?>.from(row as Map));
        }
      }
    });
    notifyListeners();
  }
}
