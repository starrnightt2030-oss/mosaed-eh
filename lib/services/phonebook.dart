import 'package:flutter/services.dart';

enum ContactsAccess { granted, denied, blocked }

/// The phone's own contacts. Only what this app wrote there is ever removed.
abstract class PhoneBook {
  /// Asks the user when needed.
  Future<ContactsAccess> access();

  /// Whether access was already given. Never asks.
  Future<bool> allowed();

  Future<void> openSettings();

  /// Saves each phone under its name, and returns the phones that the user
  /// already had, which are left as they are.
  Future<Set<String>> save(Map<String, String> names);

  Future<void> remove(Map<String, String> names);

  /// Those that are no longer there under the name this app gave.
  Future<Set<String>> gone(Map<String, String> names);
}

class AndroidPhoneBook implements PhoneBook {
  static const _channel = MethodChannel('mosaed/contacts');

  static List<Map<String, String>> _items(Map<String, String> names) => [
    for (final e in names.entries) {'phone': e.key, 'name': e.value},
  ];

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
  Future<Set<String>> save(Map<String, String> names) async {
    final r = await _channel.invokeMapMethod<String, String>(
      'save',
      _items(names),
    );
    return {
      for (final e in r!.entries)
        if (e.value == 'own') e.key,
    };
  }

  @override
  Future<void> remove(Map<String, String> names) =>
      _channel.invokeMethod('remove', _items(names));

  @override
  Future<Set<String>> gone(Map<String, String> names) async =>
      (await _channel.invokeListMethod<String>('gone', _items(names)))!.toSet();
}
