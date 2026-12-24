import 'dart:ui';

import 'package:mosaed_eh/phone/extractor.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phone_numbers_parser/phone_numbers_parser.dart';

List<String> ok(String line) => extractFromLine(
  OcrLine(line),
  IsoCode.EG,
).map((n) => '${n.parsed.e164} ${n.parsed.quality.name}').toList();

void main() {
  test('reads international numbers in the formats WhatsApp shows', () {
    // Same shapes and countries as the sample screenshot, made-up digits.
    expect(ok('+213 666 12 34 56'), ['+213666123456 ok']);
    expect(ok('+249 90 123 4567'), ['+249901234567 ok']);
    expect(ok('+34 632 12 34 56'), ['+34632123456 ok']);
    expect(ok('+49 1578 1234567'), ['+4915781234567 ok']);
    expect(ok('+962 7 8123 4567'), ['+962781234567 ok']);
    expect(ok('+967 776 123 456'), ['+967776123456 ok']);
    expect(ok('+972 59-412-3456'), ['+972594123456 ok']);
  });

  test('uses the default country for local numbers', () {
    expect(ok('0100 555 0142'), ['+201005550142 ok']);
    expect(ok('٠١٠٠٥٥٥٠١٤٢'), ['+201005550142 ok']);
    expect(ok('00201005550142'), ['+201005550142 ok']);
  });

  test('marks doubtful readings for review', () {
    expect(ok('+20 1OO 555 0142'), ['+201005550142 check']);
    expect(ok('213 666 12 34 56'), ['+213666123456 check']);
    expect(ok('+966 55 501 47'), ['+9665550147 invalid']);
  });

  test('ignores clocks, dates, prices and words', () {
    for (final s in [
      '1:16',
      '24/12/2026',
      '2026-12-24',
      '53 KB/S',
      'Bill Solo',
      '1500 EGP',
    ]) {
      expect(ok(s), isEmpty, reason: s);
    }
  });

  test('finds several numbers on one line', () {
    expect(ok('01005550142 01115550127'), [
      '+201005550142 ok',
      '+201115550127 ok',
    ]);
    expect(ok('Ali +20 100 555 0142 / Sara +971 50 555 0118').length, 2);
  });

  test('joins a number split into two pieces, top to bottom order', () {
    final found = extractFromLines(const [
      OcrLine('+213 666 12 34 56', Rect.fromLTWH(0, 100, 300, 30)),
      OcrLine('1578 1234567', Rect.fromLTWH(70, 0, 200, 30)),
      OcrLine('+49', Rect.fromLTWH(0, 0, 60, 30)),
    ], IsoCode.EG);
    expect(found.map((n) => n.parsed.e164), [
      '+4915781234567',
      '+213666123456',
    ]);
    expect(found.first.parsed.quality, NumberQuality.check);
  });
}
