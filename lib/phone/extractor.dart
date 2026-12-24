import 'dart:ui' show Rect;

import 'package:phone_numbers_parser/phone_numbers_parser.dart';

/// One line of text read from an image, with its place in the image.
class OcrLine {
  const OcrLine(this.text, [this.box]);
  final String text;
  final Rect? box;
}

/// ok: a valid mobile number, read without corrections.
/// check: usable, but something about it needs a human look.
/// invalid: not a valid number as it stands; it must be edited or dropped.
enum NumberQuality { ok, check, invalid }

class ParsedNumber {
  const ParsedNumber(this.e164, this.iso, this.quality, [this.note]);
  final String e164;
  final IsoCode? iso;
  final NumberQuality quality;
  final String? note;
}

class FoundNumber {
  FoundNumber(this.raw, this.parsed, this.box);
  final String raw;
  final ParsedNumber parsed;
  final Rect? box;
}

const _lookAlikes = {
  'O': '0',
  'o': '0',
  'Q': '0',
  'D': '0',
  'I': '1',
  'l': '1',
  '|': '1',
  '!': '1',
  'Z': '2',
  'z': '2',
  'S': '5',
  's': '5',
  'B': '8',
};

/// Latin digits, plain spaces and hyphens, no invisible direction marks.
String normalizeText(String input) {
  final out = StringBuffer();
  for (final r in input.runes) {
    if (r >= 0x0660 && r <= 0x0669) {
      out.write(r - 0x0660);
    } else if (r >= 0x06F0 && r <= 0x06F9) {
      out.write(r - 0x06F0);
    } else if (r == 0xFF0B) {
      out.write('+');
    } else if (r == 0x00A0 || (r >= 0x2000 && r <= 0x200A) || r == 0x202F) {
      out.write(' ');
    } else if ((r >= 0x2010 && r <= 0x2015) || r == 0x2212) {
      out.write('-');
    } else if ((r >= 0x200B && r <= 0x200F) ||
        (r >= 0x202A && r <= 0x202E) ||
        (r >= 0x2066 && r <= 0x2069) ||
        r == 0x061C ||
        r == 0xFEFF) {
      continue;
    } else {
      out.writeCharCode(r);
    }
  }
  return out.toString();
}

/// Checks a single number, as typed by the user or read from an image.
ParsedNumber parseNumber(String input, IsoCode defaultCountry) {
  final text = normalizeText(input).trim();
  var digits = text.replaceAll(RegExp(r'\D'), '');
  var plus = text.startsWith('+');
  if (!plus && digits.startsWith('00')) {
    plus = true;
    digits = digits.substring(2);
  }
  if (digits.length < 7 || digits.length > 15) {
    return ParsedNumber(
      '${plus ? '+' : ''}$digits',
      null,
      NumberQuality.invalid,
      'طول الرقم غير صحيح',
    );
  }

  if (plus) return _international(digits);

  final local = _tryParse(
    () => PhoneNumber.parse(digits, destinationCountry: defaultCountry),
  );
  if (local != null && local.isValid(type: PhoneNumberType.mobile)) {
    return ParsedNumber(local.international, local.isoCode, NumberQuality.ok);
  }
  // A number that lost its + in the picture.
  final intl = _international(digits);
  if (intl.quality != NumberQuality.invalid) {
    return ParsedNumber(
      intl.e164,
      intl.iso,
      NumberQuality.check,
      'علامة + مش ظاهرة، راجع كود الدولة',
    );
  }
  if (local != null && local.isValid()) {
    return ParsedNumber(
      local.international,
      local.isoCode,
      NumberQuality.check,
      'شكله رقم أرضي',
    );
  }
  return ParsedNumber(digits, null, NumberQuality.invalid, 'رقم غير صحيح');
}

ParsedNumber _international(String digits) {
  final e164 = '+$digits';
  final p = _tryParse(() => PhoneNumber.parse(e164));
  if (p == null || !p.isValid()) {
    return ParsedNumber(
      e164,
      p?.isoCode,
      NumberQuality.invalid,
      'الرقم ناقص أو زايد عن طول أرقام الدولة',
    );
  }
  if (p.international != e164) {
    return ParsedNumber(
      p.international,
      p.isoCode,
      NumberQuality.check,
      'اتظبطت صيغة الرقم، راجعه',
    );
  }
  if (!p.isValid(type: PhoneNumberType.mobile)) {
    return ParsedNumber(e164, p.isoCode, NumberQuality.check, 'شكله رقم أرضي');
  }
  return ParsedNumber(e164, p.isoCode, NumberQuality.ok);
}

PhoneNumber? _tryParse(PhoneNumber Function() f) {
  try {
    return f();
  } catch (_) {
    return null;
  }
}

final _date = RegExp(
  r'(?<!\d)(?:\d{1,2}[-./]\d{1,2}[-./](?:19|20)\d{2}|(?:19|20)\d{2}[-./]\d{1,2}[-./]\d{1,2})(?!\d)',
);
final _numberish = RegExp(r'^[\d+()\-.OoQDIl|!ZzSsB]+$');
final _candidate = RegExp(r'\+?[\d][\d ().\-]*\d');

/// Finds the numbers in one line of text.
List<FoundNumber> extractFromLine(OcrLine line, IsoCode defaultCountry) {
  var corrected = false;
  final tokens = normalizeText(line.text)
      .replaceAll(_date, ' ~ ')
      .split(RegExp(r'\s+'))
      .map((t) {
        final real = RegExp(r'\d').allMatches(t).length;
        if (real == 0) return RegExp(r'^[+()\-.]+$').hasMatch(t) ? t : '~';
        var s = t;
        // OCR sometimes reads the leading + as a "t".
        if (RegExp(r'^[t†]\d').hasMatch(s)) {
          s = '+${s.substring(1)}';
          corrected = true;
        }
        final letters = s.split('').where(_lookAlikes.containsKey).length;
        if (letters > 0 && letters <= 2 && _numberish.hasMatch(s)) {
          s = s.split('').map((c) => _lookAlikes[c] ?? c).join();
          corrected = true;
        }
        return s;
      })
      .join(' ');

  final text = tokens
      .replaceAll(RegExp(r'\+\s+(?=[\d(])'), '+')
      .replaceAll('+(', '+');
  final out = <FoundNumber>[];

  void add(String raw) {
    final digits = raw.replaceAll(RegExp(r'\D'), '');
    if (digits.length < 7) return;
    if (digits.length > 15 && raw.trim().contains(' ')) {
      // Several numbers side by side.
      for (final part in raw.trim().split(' ')) {
        add(part);
      }
      return;
    }
    var p = parseNumber(raw, defaultCountry);
    if (corrected && p.quality == NumberQuality.ok) {
      p = ParsedNumber(
        p.e164,
        p.iso,
        NumberQuality.check,
        'حرف اتقرا مكان رقم واتصلّح، راجعه',
      );
    }
    // Digits without + that fit no country are most likely not a phone.
    if (p.quality == NumberQuality.invalid &&
        !raw.startsWith('+') &&
        digits.length < 9) {
      return;
    }
    out.add(FoundNumber(raw.trim(), p, line.box));
  }

  for (final m in _candidate.allMatches(text)) {
    add(m.group(0)!);
  }
  return out;
}

/// Finds the numbers in a whole image. A number that the reader split into
/// side-by-side pieces is joined again, and marked for review.
List<FoundNumber> extractFromLines(
  List<OcrLine> lines,
  IsoCode defaultCountry,
) {
  final results = List<List<FoundNumber>>.generate(
    lines.length,
    (i) => extractFromLine(lines[i], defaultCountry),
  );
  final used = <int>{};

  bool weak(int i) =>
      !used.contains(i) &&
      results[i].every((n) => n.parsed.quality == NumberQuality.invalid) &&
      RegExp(r'\d').hasMatch(normalizeText(lines[i].text));

  for (var i = 0; i < lines.length; i++) {
    final a = lines[i].box;
    if (a == null || !weak(i)) continue;
    for (var j = 0; j < lines.length; j++) {
      final b = lines[j].box;
      if (j == i || b == null || !weak(j) || b.left < a.left) continue;
      final overlap =
          (a.bottom < b.bottom ? a.bottom : b.bottom) -
          (a.top > b.top ? a.top : b.top);
      final h = a.height < b.height ? a.height : b.height;
      if (h <= 0 || overlap < h * .6 || b.left - a.right > h * 2.5) continue;
      final joined = extractFromLine(
        OcrLine('${lines[i].text} ${lines[j].text}', a.expandToInclude(b)),
        defaultCountry,
      );
      if (joined.length == 1 &&
          joined.single.parsed.quality != NumberQuality.invalid) {
        final n = joined.single;
        results[i] = [
          FoundNumber(
            n.raw,
            ParsedNumber(
              n.parsed.e164,
              n.parsed.iso,
              NumberQuality.check,
              n.parsed.note ?? 'الرقم اتقرا على جزئين، راجعه',
            ),
            n.box,
          ),
        ];
        results[j] = [];
        used.addAll([i, j]);
        break;
      }
    }
  }

  final order = List<int>.generate(lines.length, (i) => i)
    ..sort(
      (x, y) => (lines[x].box?.top ?? x.toDouble()).compareTo(
        lines[y].box?.top ?? y.toDouble(),
      ),
    );
  return [for (final i in order) ...results[i]];
}
