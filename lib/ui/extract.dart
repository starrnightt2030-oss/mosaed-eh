import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phone_numbers_parser/phone_numbers_parser.dart';

import '../app.dart';
import '../data/models.dart';
import '../phone/extractor.dart';
import '../services/fx.dart';
import 'effects.dart';
import 'format.dart';
import 'review.dart';
import 'theme.dart';

class ExtractPage extends StatefulWidget {
  const ExtractPage({super.key, this.groupId});

  /// The group to add to, or null to start with a new one.
  final int? groupId;

  @override
  State<ExtractPage> createState() => _ExtractPageState();
}

class _ExtractPageState extends State<ExtractPage> {
  final _images = <String>[];
  final _name = TextEditingController();
  late int? _groupId = widget.groupId;
  var _busy = false;
  var _read = 0;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    try {
      final picked = await ImagePicker().pickMultiImage();
      if (!mounted) return;
      setState(
        () => _images.addAll(
          picked.map((x) => x.path).where((p) => !_images.contains(p)),
        ),
      );
    } catch (_) {
      if (mounted) say(context, 'مقدرتش أفتح الصور، جرّب تاني');
    }
  }

  Future<void> _extract() async {
    final name = _name.text.trim();
    if (_groupId == null && name.isEmpty) {
      return say(context, 'اكتب اسم الجروب الأول');
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _read = 0;
    });
    fx.play(Sound.scan);
    final country = await defaultCountry();
    final found = <ReviewItem>[];
    final failed = <int>[];
    for (final (i, path) in _images.indexed) {
      try {
        final lines = await reader.read(path);
        found.addAll(
          extractFromLines(
            lines,
            country,
          ).map((n) => ReviewItem(path, n.box, n.raw, n.parsed)),
        );
      } catch (_) {
        failed.add(i + 1);
      }
      if (!mounted) return;
      setState(() => _read = i + 1);
    }
    final group = _groupId == null ? null : await repo.group(_groupId!);
    final existing = group == null
        ? <String>{}
        : (await repo.contacts(group.id)).map((c) => c.phone).toSet();
    if (!mounted) return;
    setState(() => _busy = false);
    if (failed.isNotEmpty) {
      say(context, 'مقدرتش أقرا الصورة رقم ${failed.join(' و')}');
    }
    fx.play(found.isEmpty ? Sound.failed : Sound.found);
    if (found.isEmpty) {
      if (failed.isEmpty) {
        say(context, 'ملقتش أرقام في الصور. جرّب صورة أوضح');
      }
      return;
    }
    replaceWith(
      context,
      ReviewPage(
        found: found,
        country: country,
        existing: existing,
        groupId: group?.id,
        groupName: group?.name ?? name,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Live<List<Group>>(
    load: repo.groups,
    builder: (context, groups) => AppPage(
      title: 'استخراج أرقام',
      bottom: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          BigButton(
            _busy
                ? 'بقرا الصورة ${(_read + 1).clamp(1, _images.length)} من ${_images.length}'
                : 'استخرج الأرقام',
            _images.isEmpty ? null : _extract,
            icon: 'cam',
            busy: _busy,
          ),
          const SizedBox(height: 10),
          Text(
            'القراءة بتتم على موبايلك من غير إنترنت',
            textAlign: TextAlign.center,
            style: body(13, color: muted),
          ),
        ],
      ),
      children: [
        Row(
          children: [
            Expanded(child: Text('الصور', style: head(19))),
            if (_images.isNotEmpty)
              Pill(
                count(_images.length, 'صورة واحدة', 'صورتين', 'صور', 'صورة'),
              ),
          ],
        ),
        const SizedBox(height: 10),
        if (_images.isNotEmpty) ...[
          GridView.count(
            crossAxisCount: 3,
            shrinkWrap: true,
            padding: EdgeInsets.zero,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: .66,
            children: [for (final (i, p) in _images.indexed) _thumb(i, p)],
          ),
          const SizedBox(height: 10),
        ],
        _DashedButton(
          _images.isEmpty ? 'اختار صور من الموبايل' : 'ضيف صور كمان',
          _busy ? null : _pick,
          tall: _images.isEmpty,
        ),
        const SizedBox(height: 22),
        Text('هتتحفظ في', style: head(19)),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            Choice(
              'جروب جديد',
              _groupId == null,
              () => setState(() => _groupId = null),
            ),
            for (final g in groups)
              Choice(
                g.name,
                _groupId == g.id,
                () => setState(() => _groupId = g.id),
              ),
          ],
        ),
        if (_groupId == null) ...[
          const SizedBox(height: 14),
          Text('اسم الجروب الجديد', style: body(14, color: muted)),
          const SizedBox(height: 6),
          TextField(
            controller: _name,
            style: body(16),
            decoration: fieldDecoration(hint: 'مثال: مشتركين فبراير'),
          ),
        ],
      ],
    ),
  );

  Widget _thumb(int index, String path) => ClipRRect(
    borderRadius: arch(40, 18),
    child: Stack(
      fit: StackFit.expand,
      children: [
        ColoredBox(
          color: Colors.white,
          child: Image.file(
            File(path),
            fit: BoxFit.cover,
            cacheWidth: 360,
            alignment: Alignment.topCenter,
            errorBuilder: (_, _, _) => Center(child: ic('img', color: muted)),
          ),
        ),
        if (_busy && index == _read) const ScanBeam(),
        if (_busy && index < _read)
          ColoredBox(
            color: forest.withValues(alpha: .55),
            child: Center(child: ic('check', size: 40, color: live, w: 2.6)),
          ),
        if (!_busy)
          Align(
            alignment: Alignment.bottomLeft,
            child: Semantics(
              button: true,
              label: 'شيل الصورة',
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => setState(() => _images.remove(path)),
                child: Padding(
                  padding: const EdgeInsets.all(9),
                  child: Container(
                    width: 30,
                    height: 30,
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(
                      color: ink,
                      shape: BoxShape.circle,
                    ),
                    child: ic('x', size: 16, color: Colors.white, w: 2.6),
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

class _DashedButton extends StatelessWidget {
  const _DashedButton(this.text, this.onTap, {this.tall = false});
  final String text;
  final VoidCallback? onTap;
  final bool tall;

  @override
  Widget build(BuildContext context) => CustomPaint(
    foregroundPainter: _Dashes(),
    child: Tile(
      onTap: onTap,
      color: ground,
      radius: BorderRadius.circular(18),
      child: SizedBox(
        height: tall ? 150 : 56,
        child: Flex(
          direction: tall ? Axis.vertical : Axis.horizontal,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            ic('img', size: tall ? 40 : 22, color: tall ? green : ink),
            const SizedBox.square(dimension: 8),
            Text(text, style: body(16, weight: 600)),
          ],
        ),
      ),
    ),
  );
}

class _Dashes extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF7FB593)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          (Offset.zero & size).deflate(1),
          const Radius.circular(18),
        ),
      );
    for (final m in path.computeMetrics()) {
      for (var d = 0.0; d < m.length; d += 11) {
        canvas.drawPath(m.extractPath(d, d + 6), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_Dashes old) => false;
}

/// One number on the review screen, with where it came from.
class ReviewItem {
  ReviewItem(this.image, this.box, this.raw, this.parsed);
  final String image;
  final Rect? box;
  final String raw;
  ParsedNumber parsed;

  void edit(String text, IsoCode country) {
    final p = parseNumber(text, country);
    // The user has now looked at it, so a doubtful reading is settled.
    parsed = p.quality == NumberQuality.check
        ? ParsedNumber(p.e164, p.iso, NumberQuality.ok)
        : p;
  }
}
