import 'package:flutter/services.dart';

enum WhatsAppApp {
  regular('com.whatsapp', 'واتساب'),
  business('com.whatsapp.w4b', 'واتساب بيزنس');

  const WhatsAppApp(this.package, this.label);
  final String package;
  final String label;
}

/// How a message leaves the app. The manual sender below only opens WhatsApp;
/// an official API sender can take its place without touching the screens.
abstract class MessageSender {
  Future<List<WhatsAppApp>> installed();

  /// Opens the chat with [text] typed in. The user presses send.
  Future<void> openChat(WhatsAppApp app, String phone, String text);

  /// Hands an image to WhatsApp. The user picks the chat and presses send.
  Future<void> shareImage(WhatsAppApp app, String path);
}

class ManualWhatsAppSender implements MessageSender {
  static const _channel = MethodChannel('mosaed/whatsapp');

  @override
  Future<List<WhatsAppApp>> installed() async {
    final r = await _channel.invokeListMethod<String>('installed') ?? [];
    return WhatsAppApp.values.where((a) => r.contains(a.package)).toList();
  }

  @override
  Future<void> openChat(WhatsAppApp app, String phone, String text) =>
      _channel.invokeMethod('openChat', {
        'package': app.package,
        'phone': phone.replaceAll(RegExp(r'\D'), ''),
        'text': text,
      });

  @override
  Future<void> shareImage(WhatsAppApp app, String path) => _channel
      .invokeMethod('shareImage', {'package': app.package, 'path': path});
}
