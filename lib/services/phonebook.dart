import 'package:flutter/services.dart';

enum ContactsAccess { granted, denied, blocked }

/// Where contacts are kept: an account, or the phone itself.
class ContactPlace {
  const ContactPlace(this.type, this.name, [this.count = 0]);

  static const phone = ContactPlace('', '');

  final String type;
  final String name;

  /// The user's own contacts there.
  final int count;

  String get label => switch (type) {
    'com.google' => 'Google ($name)',
    'com.osp.app.signin' => 'Samsung ($name)',
    _ => 'ذاكرة الموبايل',
  };

  @override
  bool operator ==(Object other) =>
      other is ContactPlace && other.type == type && other.name == name;
  @override
  int get hashCode => Object.hash(type, name);
}

typedef SaveResult = ({
  Set<String> own,
  Set<String> failed,
  ContactPlace place,
});

/// The phone's own contacts. Only what this app wrote there is ever removed.
abstract class PhoneBook {
  /// Asks the user when needed.
  Future<ContactsAccess> access();

  /// Whether access was already given. Never asks.
  Future<bool> allowed();

  Future<void> openSettings();

  /// The places to choose from, best first, and which of [names] are kept in
  /// another one than [chosen], or than the best.
  Future<({List<ContactPlace> places, Set<String> elsewhere})> places(
    Map<String, String> names,
    ContactPlace? chosen,
  );

  /// Saves each phone under its name. Those that the user already had are
  /// left as they are, and those that the phone does not then list have
  /// failed. With [move], what this app saved before is replaced.
  Future<SaveResult> save(
    Map<String, String> names, {
    ContactPlace? to,
    bool move = false,
  });

  Future<void> remove(Map<String, String> names);

  /// Those that are no longer there under the name this app gave.
  Future<Set<String>> gone(Map<String, String> names);

  /// Shows [phone], or all contacts, in the phone's contacts app.
  Future<bool> open([String? phone]);
}

class AndroidPhoneBook implements PhoneBook {
  static const _channel = MethodChannel('mosaed/contacts');

  static Map<String, Object?> _args(
    Map<String, String> names, [
    ContactPlace? place,
  ]) => {
    'items': [
      for (final e in names.entries) {'phone': e.key, 'name': e.value},
    ],
    'type': place?.type,
    'name': place?.name,
  };

  @override
  Future<ContactsAccess> access() async => ContactsAccess.values.byName(
    (await _channel.invokeMethod<String>('access'))!,
  );

  @override
  Future<bool> allowed() async =>
      await _channel.invokeMethod<bool>('allowed') ?? false;

  @override
  Future<void> openSettings() => _channel.invokeMethod('settings');

  @override
  Future<({List<ContactPlace> places, Set<String> elsewhere})> places(
    Map<String, String> names,
    ContactPlace? chosen,
  ) async {
    final r = (await _channel.invokeMapMethod<String, Object?>(
      'places',
      _args(names, chosen),
    ))!;
    return (
      places: [
        for (final p in (r['places'] as List).cast<Map<Object?, Object?>>())
          ContactPlace(
            p['type'] as String,
            p['name'] as String,
            p['count'] as int,
          ),
      ],
      elsewhere: (r['elsewhere'] as List).cast<String>().toSet(),
    );
  }

  @override
  Future<SaveResult> save(
    Map<String, String> names, {
    ContactPlace? to,
    bool move = false,
  }) async {
    final r = (await _channel.invokeMapMethod<String, Object?>('save', {
      ..._args(names, to),
      'move': move,
    }))!;
    final status = (r['status'] as Map).cast<String, String>();
    Set<String> those(String s) => {
      for (final e in status.entries)
        if (e.value == s) e.key,
    };
    return (
      own: those('own'),
      failed: those('failed'),
      place: ContactPlace(r['type'] as String, r['name'] as String),
    );
  }

  @override
  Future<void> remove(Map<String, String> names) =>
      _channel.invokeMethod('remove', _args(names));

  @override
  Future<Set<String>> gone(Map<String, String> names) async =>
      (await _channel.invokeListMethod<String>('gone', _args(names)))!.toSet();

  @override
  Future<bool> open([String? phone]) async =>
      await _channel.invokeMethod<bool>('open', {'phone': phone}) ?? false;
}
