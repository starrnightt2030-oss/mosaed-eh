import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

import 'app.dart';
import 'data/repo.dart';
import 'services/ocr.dart';
import 'services/phonebook.dart';
import 'services/sender.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // The files folder: WhatsApp may read images/ inside it (share_paths.xml).
  final files = await getApplicationSupportDirectory();
  repo = await Repo.open(
    databaseFactory,
    p.join(files.path, 'mosaed.db'),
    Directory(p.join(files.path, 'images')),
  );
  sender = ManualWhatsAppSender();
  reader = MlKitReader();
  phoneBook = AndroidPhoneBook();
  await loadFx();
  runApp(MosaedApp(started: await repo.setting('started') != null));
}
