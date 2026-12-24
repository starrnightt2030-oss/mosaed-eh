import 'dart:io';

import 'package:mosaed_eh/data/models.dart';
import 'package:mosaed_eh/data/repo.dart';
import 'package:mosaed_eh/services/files.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late Directory dir;
  late Repo repo;
  Future<Repo> open(String name) => Repo.open(
    databaseFactoryFfi,
    '${dir.path}/$name.db',
    Directory('${dir.path}/$name-images'),
  );

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('mosaed');
    repo = await open('a');
  });
  tearDown(() async {
    await repo.db.close();
    await dir.delete(recursive: true);
  });

  test('a group keeps each number once', () async {
    final g = await repo.addGroup('يناير');
    expect(
      await repo.addContacts(g, {'+201005550142': 'EG', '+971505550118': 'AE'}),
      2,
    );
    expect(await repo.addContacts(g, {'+201005550142': 'EG'}), 0);
    expect((await repo.group(g))!.contacts, 2);
  });

  test(
    'campaign skips blocked numbers, runs one at a time, then can repeat',
    () async {
      final g = await repo.addGroup('يناير');
      await repo.addContacts(g, {'+201005550142': 'EG', '+971505550118': 'AE'});
      await repo.setBlocked('+971505550118', true);
      final c = await repo.startCampaign(g, 'أهلًا', null);
      final r = await repo.recipients(c);
      expect(r.map((x) => x.phone), ['+201005550142']);
      expect(r.single.status, SendStatus.pending);
      await expectLater(repo.startCampaign(g, 'x', null), throwsStateError);
      await repo.setStatus(r.single.id, SendStatus.delivered);
      await repo.finishCampaign(c);
      expect((await repo.group(g))!.doneCampaigns, 1);
      expect((await repo.group(g))!.activeCampaign, isNull);
      await repo.startCampaign(g, 'تاني', null);
    },
  );

  test('a campaign with nobody to message is not created', () async {
    final g = await repo.addGroup('فاضي');
    await expectLater(repo.startCampaign(g, 'x', null), throwsStateError);
    expect(await repo.campaigns(g), isEmpty);
  });

  test('backup restores everything, and a bad one changes nothing', () async {
    final src = File('${dir.path}/p.png')..writeAsBytesSync([1, 2, 3]);
    final image = await repo.importImage(src.path);
    await repo.saveTemplate(title: 'ترحيب', body: 'أهلًا', image: image);
    final g = await repo.addGroup('يناير');
    await repo.addContacts(g, {'+201005550142': 'EG'});
    await repo.startCampaign(g, 'x', image);
    final bytes = await makeBackup(repo);

    final other = await open('b');
    await other.addGroup('قديم');
    await expectLater(other.restore({'groups': []}), throwsA(anything));
    expect((await other.groups()).single.name, 'قديم');
    await restoreBackup(other, bytes);
    expect((await other.groups()).single.name, 'يناير');
    expect((await other.templates()).single.body, 'أهلًا');
    expect(other.imageFile(image).readAsBytesSync(), [1, 2, 3]);
    await other.db.close();
  });

  test('a version 1.0 database keeps its data', () async {
    final path = '${dir.path}/old.db';
    final old = await databaseFactoryFfiNoIsolate.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (d, _) async {
          await d.execute(
            'CREATE TABLE groups(id INTEGER PRIMARY KEY, name TEXT NOT NULL, created_at INTEGER NOT NULL)',
          );
          await d.execute(
            'CREATE TABLE contacts(id INTEGER PRIMARY KEY, group_id INTEGER NOT NULL REFERENCES groups(id) ON DELETE CASCADE, phone TEXT NOT NULL, iso TEXT, UNIQUE(group_id, phone))',
          );
          await d.execute('CREATE TABLE blocklist(phone TEXT PRIMARY KEY)');
          await d.insert('groups', {'id': 1, 'name': 'قديم', 'created_at': 1});
          await d.insert('contacts', {'group_id': 1, 'phone': '+201005550142'});
        },
      ),
    );
    await old.close();
    final now = await Repo.open(
      databaseFactoryFfiNoIsolate,
      path,
      Directory('${dir.path}/i'),
    );
    expect((await now.contacts(1)).single.inPhone, isFalse);
    await now.addToPhonebook({'+201005550142': 'عميل 001'});
    expect((await now.contacts(1)).single.savedAs, 'عميل 001');
    await now.db.close();
  });

  test('automatic names follow on from the ones in use', () async {
    await repo.addToPhonebook({
      '+1': '🌟 عميل 009',
      '+2': 'عميل 050',
      '+3': '🌟 عميل قديم 070',
      '+4': null,
    });
    expect(await repo.aliasNames('🌟 عميل', ['+5', '+6']), {
      '+5': '🌟 عميل 010',
      '+6': '🌟 عميل 011',
    });
    expect((await repo.aliasNames('📞', ['+7'])).values.single, '📞 001');
    expect(await repo.savedNames(), hasLength(3));
  });

  test('restores a backup made before the phonebook', () async {
    await repo.addGroup('يناير');
    final data = await repo.dump()
      ..remove('phonebook');
    await repo.restore(data);
    expect((await repo.groups()).single.name, 'يناير');
  });

  test('writes the Excel file', () async {
    final g = await repo.addGroup('يناير');
    await repo.addContacts(g, {'+201005550142': 'EG'});
    File('/tmp/out.xlsx')
        .writeAsBytesSync(contactsToXlsx(await repo.contacts(g)));
  });
}
