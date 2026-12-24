import 'dart:io';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:phone_numbers_parser/phone_numbers_parser.dart';

import '../app.dart';
import '../phone/countries.dart';
import '../phone/extractor.dart';
import 'extract.dart';
import '../services/fx.dart';
import 'format.dart';
import 'groups.dart';
import 'theme.dart';

class ReviewPage extends StatefulWidget {
  const ReviewPage({
    super.key,
    required this.found,
    required this.country,
    required this.existing,
    required this.groupName,
    this.groupId,
  });
  final List<ReviewItem> found;
  final IsoCode country;

  /// Numbers already in the group.
  final Set<String> existing;
  final String groupName;
  final int? groupId;

  @override
  State<ReviewPage> createState() => _ReviewPageState();
}

class _ReviewPageState extends State<ReviewPage> {
  late final List<ReviewItem> _items;
  final _images = <String, Future<_Picture?>>{};
  var _duplicates = 0;
  ReviewItem? _open;
  var _saving = false;

  @override
  void initState() {
    super.initState();
    final seen = {...widget.existing};
    _items = [];
    for (final item in widget.found) {
      if (seen.add(item.parsed.e164)) {
        _items.add(item);
      } else {
        _duplicates++;
      }
    }
    _items.sort((a, b) => b.parsed.quality.index - a.parsed.quality.index);
  }

  @override
  void dispose() {
    for (final f in _images.values) {
      f.then((p) => p?.image.dispose());
    }
    super.dispose();
  }

  int _count(NumberQuality q) =>
      _items.where((i) => i.parsed.quality == q).length;

  Map<String, String?> get _valid => {
    for (final i in _items)
      if (i.parsed.quality != NumberQuality.invalid &&
          !widget.existing.contains(i.parsed.e164))
        i.parsed.e164: i.parsed.iso?.name,
  };

  Future<void> _save() async {
    final bad = _count(NumberQuality.invalid);
    if (bad > 0 &&
        !await confirm(
          context,
          'فيه ${numbers(bad)} لسه غلط',
          'هحفظ الأرقام السليمة بس، والغلط مش هيتحفظ.',
          'احفظ السليم',
        )) {
      return;
    }
    if (!mounted || _saving) return;
    setState(() => _saving = true);
    final id = widget.groupId ?? await repo.addGroup(widget.groupName);
    await repo.addContacts(id, _valid);
    fx.play(Sound.saved);
    if (mounted) replaceWith(context, GroupPage(id));
  }

  @override
  Widget build(BuildContext context) {
    final valid = _valid.length;
    final review = _count(NumberQuality.invalid) + _count(NumberQuality.check);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (await confirm(
              context,
              'تسيب الأرقام؟',
              'الأرقام دي لسه ما اتحفظتش.',
              'سيبها',
              danger: true,
            ) &&
            context.mounted) {
          Navigator.of(context).pop();
        }
      },
      child: AppPage(
        title: 'راجع الأرقام',
        subtitle: widget.groupName,
        bottom: BigButton(
          valid == 0
              ? 'مفيش أرقام جديدة تتحفظ'
              : 'احفظ ${numbers(valid)} في الجروب',
          valid == 0 ? null : _save,
          icon: 'check',
          busy: _saving,
        ),
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Stat(
                  _count(NumberQuality.ok),
                  'رقم سليم',
                  color: green,
                  textColor: Colors.white,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(child: Stat(review, 'محتاج مراجعة', color: amber)),
              const SizedBox(width: 10),
              Expanded(child: Stat(_duplicates, 'مكرر واتشال')),
            ],
          ),
          const SizedBox(height: 12),
          for (final item in _items) ...[
            _ItemCard(
              key: ObjectKey(item),
              item: item,
              open: item == _open || item.parsed.quality != NumberQuality.ok,
              picture: _images[item.image] ??= _Picture.load(item.image),
              onEdit: (t) => setState(() {
                _open = item;
                item.edit(t, widget.country);
              }),
              onOpen: () => setState(() => _open = item),
              onClose: () => setState(() {
                _open = null;
                final p = item.parsed;
                item.parsed = ParsedNumber(p.e164, p.iso, NumberQuality.ok);
              }),
              onDelete: () => setState(() => _items.remove(item)),
            ),
            const SizedBox(height: 10),
          ],
        ],
      ),
    );
  }
}

class _ItemCard extends StatefulWidget {
  const _ItemCard({
    super.key,
    required this.item,
    required this.open,
    required this.picture,
    required this.onEdit,
    required this.onOpen,
    required this.onClose,
    required this.onDelete,
  });
  final ReviewItem item;
  final bool open;
  final Future<_Picture?> picture;
  final ValueChanged<String> onEdit;
  final VoidCallback onOpen;
  final VoidCallback onClose;
  final VoidCallback onDelete;

  @override
  State<_ItemCard> createState() => _ItemCardState();
}

class _ItemCardState extends State<_ItemCard> {
  late final _text = TextEditingController(
    text: prettyPhone(widget.item.parsed.e164),
  );

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.item.parsed;
    if (!widget.open) {
      return Tile(
        onTap: widget.onOpen,
        radius: BorderRadius.circular(18),
        padding: const EdgeInsetsDirectional.fromSTEB(14, 8, 6, 8),
        child: Row(
          children: [
            Container(
              width: 32,
              height: 32,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: mint, borderRadius: arch(16, 9)),
              child: ic('check', size: 19, color: green, w: 2.8),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Phone(p.e164),
                  Text(countryName(p.iso?.name), style: body(13, color: muted)),
                ],
              ),
            ),
            PlainIcon('edit', 'تعديل الرقم', widget.onOpen),
          ],
        ),
      );
    }
    final bad = p.quality == NumberQuality.invalid;
    final fine = p.quality == NumberQuality.ok;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: fine ? Colors.white : const Color(0xFFFFF3CF),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        children: [
          Row(
            children: [
              ic(
                fine ? 'check' : 'alert',
                size: 21,
                color: fine ? green : honeyInk,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  fine ? countryName(p.iso?.name) : p.note ?? 'راجع الرقم ده',
                  style: body(15, weight: 600, color: fine ? green : honeyInk),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          FutureBuilder<_Picture?>(
            future: widget.picture,
            builder: (_, s) => s.data == null || widget.item.box == null
                ? Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      widget.item.raw,
                      textDirection: TextDirection.ltr,
                      textAlign: TextAlign.center,
                      style: body(17),
                    ),
                  )
                : ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: Semantics(
                      label: 'الرقم في الصورة الأصلية',
                      child: CustomPaint(
                        size: const Size(double.infinity, 58),
                        painter: _Crop(s.data!, widget.item.box!),
                      ),
                    ),
                  ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _text,
                  keyboardType: TextInputType.phone,
                  textDirection: TextDirection.ltr,
                  style: body(18, weight: 600),
                  decoration: fieldDecoration(),
                  onChanged: widget.onEdit,
                ),
              ),
              if (!bad)
                PlainIcon('check', 'الرقم صح', widget.onClose, color: green),
              PlainIcon('trash', 'احذف الرقم', widget.onDelete, color: roseInk),
            ],
          ),
        ],
      ),
    );
  }
}

/// An image kept small in memory, with its scale to the original.
class _Picture {
  _Picture(this.image, this.scale);
  final ui.Image image;
  final double scale;

  static Future<_Picture?> load(String path) async {
    try {
      final buffer = await ui.ImmutableBuffer.fromUint8List(
        await File(path).readAsBytes(),
      );
      final info = await ui.ImageDescriptor.encoded(buffer);
      final w = info.width, h = info.height;
      final long = w > h ? w : h;
      final f = long > 2400 ? 2400 / long : 1.0;
      final codec = await info.instantiateCodec(
        targetWidth: (w * f).round(),
        targetHeight: (h * f).round(),
      );
      final image = (await codec.getNextFrame()).image;
      return _Picture(image, f);
    } catch (_) {
      return null;
    }
  }
}

class _Crop extends CustomPainter {
  _Crop(this.picture, this.box);
  final _Picture picture;
  final Rect box;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = Colors.white);
    final s = picture.scale;
    final pad = box.height * .35;
    final src =
        Rect.fromLTRB(
          box.left - pad,
          box.top - pad,
          box.right + pad,
          box.bottom + pad,
        ).intersect(
          Rect.fromLTWH(
            0,
            0,
            picture.image.width / s,
            picture.image.height / s,
          ),
        );
    if (src.isEmpty) return;
    final fit = applyBoxFit(BoxFit.contain, src.size, size);
    final dst = Alignment.center.inscribe(fit.destination, Offset.zero & size);
    canvas.drawImageRect(
      picture.image,
      Rect.fromLTRB(src.left * s, src.top * s, src.right * s, src.bottom * s),
      dst,
      Paint()..filterQuality = FilterQuality.medium,
    );
  }

  @override
  bool shouldRepaint(_Crop old) => old.picture != picture || old.box != box;
}
