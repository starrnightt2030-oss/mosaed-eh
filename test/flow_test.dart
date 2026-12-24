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
      dir = await Directory.systemTemp.createTemp('mosaed');
      repo = await Repo.open(
        databaseFactoryFfiNoIsolate,
        '${dir.path}/t.db',
        Directory('${dir.path}/images'),
      );
    });
    sender = wa;
    reader = _Reader();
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

    final s = (await tester.runAsync(repo.summaries))!.single;
    expect((s.total, s.delivered, s.sent, s.campaign.done), (2, 1, 1, true));
    expect(SendStatus.values, contains(SendStatus.opened));
    await tester.runAsync(() async {
      await repo.db.close();
      await dir.delete(recursive: true);
    });
  });
}
