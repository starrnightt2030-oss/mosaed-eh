import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mosaed_eh/app.dart';
import 'package:mosaed_eh/data/models.dart';
import 'package:mosaed_eh/data/repo.dart';
import 'package:mosaed_eh/phone/extractor.dart';
import 'package:mosaed_eh/services/ocr.dart';
import 'package:mosaed_eh/services/phonebook.dart';
import 'package:mosaed_eh/services/sender.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _Picker extends ImagePickerPlatform with MockPlatformInterfaceMixin {
  _Picker(this.path);
  final String path;
  @override
  Future<List<XFile>> getMultiImageWithOptions({
    MultiImagePickerOptions options = const MultiImagePickerOptions(),
  }) async => [XFile(path)];
  @override
  Future<XFile?> getImageFromSource({
    required ImageSource source,
    ImagePickerOptions options = const ImagePickerOptions(),
  }) async => XFile(path);
}

class _Reader implements ImageReader {
  @override
  Future<List<OcrLine>> read(String path) async => const [
    OcrLine('1:16', Rect.fromLTWH(20, 0, 60, 30)),
    OcrLine('+20 100 555 0142', Rect.fromLTWH(20, 40, 300, 40)),
    OcrLine('+971 50 555 0118', Rect.fromLTWH(20, 100, 300, 40)),
    OcrLine('+971 50 555 0118', Rect.fromLTWH(20, 160, 300, 40)),
    OcrLine('+966 55 501 47', Rect.fromLTWH(20, 220, 300, 40)),
  ];
}

class _Sender implements MessageSender {
  final log = <String>[];
  @override
  Future<List<WhatsAppApp>> installed() async => [WhatsAppApp.business];
  @override
  Future<void> openChat(WhatsAppApp app, String phone, String text) async =>
      log.add('${app.name} $phone $text');
  @override
  Future<void> shareImage(WhatsAppApp app, String path) async =>
      log.add('image');
}

class _PhoneBook implements PhoneBook {
  /// The user already has this one, under their own name.
  final own = {'+201005550142'};
  final saved = <String, String>{};
  var answer = ContactsAccess.denied;
  @override
  Future<ContactsAccess> access() async => answer;
  @override
  Future<bool> allowed() async => answer == ContactsAccess.granted;
  @override
  Future<void> openSettings() async {}
  static const google = ContactPlace('com.google', 'me@example.com', 40);

  /// Where each one is, and whether the phone lists new ones at all.
  final at = <String, ContactPlace>{};
  var works = true;
  final opened = <String?>[];
  @override
  Future<bool> open([String? phone]) async {
    opened.add(phone);
    return true;
  }

  @override
  Future<({List<ContactPlace> places, Set<String> elsewhere})> places(
    Map<String, String> names,
    ContactPlace? chosen,
  ) async => (
    places: const [google, ContactPlace.phone],
    elsewhere: names.keys.where((p) => at[p] != (chosen ?? google)).toSet(),
  );
  @override
  Future<SaveResult> save(
    Map<String, String> names, {
    ContactPlace? to,
    bool move = false,
  }) async {
    final had = names.keys.where(own.contains).toSet();
    final place = to ?? google;
    if (!works) {
      return (
        own: had,
        failed: names.keys.toSet().difference(had),
        place: place,
      );
    }
    for (final e in names.entries) {
      if (had.contains(e.key)) continue;
      saved[e.key] = e.value;
      at[e.key] = place;
    }
    return (own: had, failed: <String>{}, place: place);
  }

  @override
  Future<void> remove(Map<String, String> names) async =>
      saved.removeWhere((phone, name) => names[phone] == name);
  @override
  Future<Set<String>> gone(Map<String, String> names) async =>
      names.keys.where((p) => saved[p] != names[p]).toSet();
}

/// With SHOTS set to a folder, saves a picture of each screen there.
final _shots = Platform.environment['SHOTS'];

void main() {
  testWidgets('from a picture to a finished campaign', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.75;
    tester.view.padding = const FakeViewPadding(top: 80, bottom: 60);
    addTearDown(tester.view.reset);

    Future<void> settle() async {
      for (var i = 0; i < 12; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 15)),
        );
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    Future<void> shot(String name) async {
      if (_shots == null) return;
      await tester.runAsync(() async {
        for (final e in find.byType(Image).evaluate()) {
          await precacheImage((e.widget as Image).image, e);
        }
      });
      await settle();
      final layer =
          tester.renderObject(find.byType(MosaedApp)).debugLayer ??
          tester.binding.renderViews.first.debugLayer!;
      await tester.runAsync(() async {
        final img = await (layer as OffsetLayer).toImage(
          const Offset(0, 0) & const Size(1080, 2340),
        );
        final data = await img.toByteData(format: ui.ImageByteFormat.png);
        await File('$_shots/$name.png')
            .writeAsBytes(data!.buffer.asUint8List());
      });
    }

    Future<void> tap(Finder f) async {
      await tester.ensureVisible(f.first);
      await tester.pump();
      await tester.tap(f.first);
      await settle();
    }

    Future<void> tapText(String t) => tap(find.text(t));

    late Directory dir;
    final wa = _Sender();
    await tester.runAsync(() async {
      for (final (family, file) in [
        ('Baloo Bhaijaan 2', 'BalooBhaijaan2'),
        ('Readex Pro', 'ReadexPro'),
      ]) {
        final bytes = File('assets/fonts/$file.ttf').readAsBytesSync();
        await (FontLoader(
          family,
        )..addFont(Future.value(ByteData.sublistView(bytes)))).load();
      }
      final emoji = File('/usr/share/fonts/truetype/noto/NotoColorEmoji.ttf');
      if (_shots != null && emoji.existsSync()) {
        await (FontLoader('Emoji')..addFont(
              Future.value(ByteData.sublistView(emoji.readAsBytesSync())),
            ))
            .load();
      }
      dir = await Directory.systemTemp.createTemp('mosaed');
      repo = await Repo.open(
        databaseFactoryFfiNoIsolate,
        '${dir.path}/t.db',
        Directory('${dir.path}/images'),
      );
    });
    sender = wa;
    reader = _Reader();
    final book = _PhoneBook();
    phoneBook = book;
    ImagePickerPlatform.instance = _Picker(
      File('assets/images/logo.png').absolute.path,
    );

    await tester.pumpWidget(const MosaedApp(started: false));
    await settle();
    await shot('01-splash');
    await tapText('يلا نبدأ');
    await shot('02-home-empty');

    // Save a text with an image, and the line on how to stop.
    await tapText('النصوص');
    await tap(find.bySemanticsLabel('نص جديد'));
    await tester.enterText(find.byType(TextField).at(0), 'مواعيد الشهر');
    await tester.enterText(
      find.byType(TextField).at(1),
      'أهلًا بيك!\nمواعيد شهر فبراير نزلت.',
    );
    await tapText('ضيف سطر "رد بكلمة توقف"');
    await tapText('ضيف صورة للرسالة');
    await shot('03-edit-text');
    await tapText('احفظ النص');
    await shot('04-texts');
    await tap(find.bySemanticsLabel('رجوع'));

    // Read a picture into a new group.
    await tapText('استخرج أرقام\nمن صورة');
    await tapText('اختار صور من الموبايل');
    await tester.enterText(find.byType(TextField), 'مشتركين فبراير');
    await shot('05-extract');
    await tapText('استخرج الأرقام');
    expect(find.text('الرقم ناقص أو زايد عن طول أرقام الدولة'), findsOneWidget);
    await shot('06-review');
    expect(find.text('احفظ رقمين في الجروب'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '+966 55 501 4712');
    await settle();
    await tapText('احفظ 3 أرقام في الجروب');
    await shot('07-group');
    expect(find.text('3 أرقام'), findsOneWidget);

    // One number asked not to be messaged.
    await tap(find.byTooltip('خيارات الرقم'));
    await shot('08-menu');
    await tapText('لا تراسلني: استبعده من كل الحملات');
    await tapText('ابدأ حملة جديدة');

    // Contacts come first: a refusal, then an automatic name for each.
    expect(find.text('🌟 مشتركين فبراير 001'), findsOneWidget);
    await tapText('سجّل رقمين على موبايلك');
    expect(book.saved, isEmpty);
    book.answer = ContactsAccess.granted;
    // The phone took them but does not show them, so nothing is claimed.
    book.works = false;
    await tapText('سجّل رقمين على موبايلك');
    expect(find.textContaining('ما ظهروش'), findsOneWidget);
    expect(find.text('سجّل رقم واحد على موبايلك'), findsOneWidget);
    book.works = true;
    await tapText('💚');
    await tester.enterText(find.byType(TextField), 'عميل');
    await settle();
    await shot('21-alias');
    await tapText('سجّل رقم واحد على موبايلك');
    expect(book.saved, {'+971505550118': '💚 عميل 001'});
    expect(find.textContaining('مكان الحفظ'), findsOneWidget);
    expect(find.text('عندك من قبل باسمه'), findsOneWidget);
    await shot('22-saved');
    await tap(find.byTooltip('امسحه من جهات الاتصال'));
    expect(book.saved, isEmpty);
    await shot('23-removed');
    await tapText('رجّع');
    expect(book.saved, {'+971505550118': '💚 عميل 001'});
    await tapText('💚 عميل 001');
    expect(book.opened, ['+971505550118']);

    // Saved by version 1.1 where the contacts app does not show it.
    expect(find.textContaining('ممكن ما يكونوش ظاهرين'), findsNothing);
    book.at['+971505550118'] = ContactPlace.phone;
    await tap(find.bySemanticsLabel('رجوع'));
    await tapText('جهات الاتصال');
    expect(find.textContaining('ممكن ما يكونوش ظاهرين'), findsOneWidget);
    await shot('24-elsewhere');
    await tapText('انقلهم عشان يظهروا');
    expect(book.at['+971505550118'], _PhoneBook.google);
    expect(find.textContaining('ممكن ما يكونوش ظاهرين'), findsNothing);
    await shot('25-moved');
    await tapText('غيّره');
    await tapText('ذاكرة الموبايل');
    expect(book.at['+971505550118'], ContactPlace.phone);
    expect(find.textContaining('ممكن ما يكونوش ظاهرين'), findsNothing);
    await tap(find.bySemanticsLabel('رجوع'));
    await tapText('ابدأ حملة جديدة');
    await tapText('مواعيد الشهر');
    await shot('09-compose');
    await tapText('ابدأ الحملة لـ رقمين');
    await shot('10-send');

    await tapText('افتح المحادثة في واتساب');
    expect(wa.log.single, startsWith('business +201005550142 أهلًا بيك!'));
    expect(wa.log.single, endsWith('رد بكلمة: توقف'));
    await shot('11-ask');
    await tapText('ابعت الصورة في نفس المحادثة');
    expect(wa.log.last, 'image');
    await tapText('بعدين');
    await tapText('افتح المحادثة في واتساب');
    expect(
      wa.log.last,
      startsWith('business +97150'),
      reason: 'later goes to the end',
    );
    expect(find.text('💚 عميل 001'), findsOneWidget);
    await tapText('وصلت');
    await shot('12-progress');
    await tap(find.bySemanticsLabel('رجوع'));
    await shot('13-group-running');
    await tap(find.bySemanticsLabel('رجوع'));
    await shot('14-home');
    await tapText('كمّل الإرسال');
    await tapText('افتح المحادثة في واتساب');
    await tapText('اتبعتت');
    expect(find.text('خلصت كل الأرقام'), findsOneWidget);
    await shot('15-all-done');
    await tapText('إنهاء الحملة');
    await shot('16-done');
    await tapText('راجع اللي اتبعتت ولسه ما وصلتش (1)');
    await shot('17-recipients');
    await tap(find.bySemanticsLabel('رجوع'));
    await tapText('ارجع للرئيسية');
    await tapText('الجروبات');
    await shot('18-groups');
    expect(find.text('تمت'), findsOneWidget);
    await tap(find.bySemanticsLabel('رجوع'));
    await tapText('الحملات');
    await shot('19-campaigns');
    await tap(find.bySemanticsLabel('رجوع'));
    await tester.drag(find.byType(ListView), const Offset(0, 900));
    await settle();
    await tap(find.bySemanticsLabel('الإعدادات'));
    await shot('20-settings');
    await tapText('1');
    expect(find.text('💚 عميل 001'), findsOneWidget);
    // Removed in the phone itself: the app stops counting it.
    book.saved.clear();
    await tap(find.bySemanticsLabel('رجوع'));
    await tapText('1');
    expect(find.text('مفيش أرقام متسجلة'), findsOneWidget);
    await tap(find.bySemanticsLabel('رجوع'));

    final s = (await tester.runAsync(repo.summaries))!.single;
    expect((s.total, s.delivered, s.sent, s.campaign.done), (2, 1, 1, true));
    expect(SendStatus.values, contains(SendStatus.opened));
    await tester.runAsync(() async {
      await repo.db.close();
      await dir.delete(recursive: true);
    });
  });
}
