import 'package:material_ui/material_ui.dart';
import 'package:phone_numbers_parser/phone_numbers_parser.dart';

import 'data/repo.dart';
import 'services/fx.dart';
import 'services/ocr.dart';
import 'services/phonebook.dart';
import 'services/sender.dart';
import 'ui/home.dart';
import 'ui/theme.dart';

/// What the screens need. Set once at start, and replaced in tests.
late Repo repo;
late MessageSender sender;
late ImageReader reader;
late PhoneBook phoneBook;
final fx = Fx();

Future<void> loadFx() async {
  fx.sounds = await repo.setting('sounds') != 'off';
  fx.touch = await repo.setting('touch') != 'off';
}

Future<IsoCode> defaultCountry() async =>
    IsoCode.values.byName(await repo.setting('country') ?? IsoCode.EG.name);

/// The chosen WhatsApp, or the other one when only that is installed.
Future<WhatsAppApp?> whatsApp() async {
  final installed = await sender.installed();
  final chosen = WhatsAppApp.values.byName(
    await repo.setting('whatsapp') ?? WhatsAppApp.regular.name,
  );
  return installed.contains(chosen) ? chosen : installed.firstOrNull;
}

class MosaedApp extends StatelessWidget {
  const MosaedApp({super.key, required this.started});
  final bool started;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'مساعد ايه',
    debugShowCheckedModeBanner: false,
    theme: appTheme(),
    locale: const Locale('ar'),
    supportedLocales: const [Locale('ar')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: started ? const HomePage() : const SplashPage(),
  );
}
