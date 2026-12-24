import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../data/models.dart';
import 'compose.dart';
import 'theme.dart';

class TextsPage extends StatelessWidget {
  const TextsPage({super.key});

  @override
  Widget build(BuildContext context) => Live<List<Template>>(
    load: repo.templates,
    builder: (context, all) => AppPage(
      title: 'النصوص',
      subtitle: 'رسايلك الجاهزة للإرسال',
      action: ArchButton(
        'plus',
        'نص جديد',
        () => go(context, const EditTextPage()),
        color: amber,
      ),
      children: [
        if (all.isEmpty)
          const Empty('مفيش نصوص لسه', 'دوس على + واكتب أول رسالة ليك.'),
        for (final t in all) ...[_card(context, t), const SizedBox(height: 12)],
      ],
    ),
  );

  Widget _card(BuildContext context, Template t) => Tile(
    onTap: () => go(context, EditTextPage(template: t)),
    radius: const BorderRadius.only(
      topLeft: Radius.circular(28),
      topRight: Radius.circular(8),
      bottomLeft: Radius.circular(28),
      bottomRight: Radius.circular(28),
    ),
    padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                t.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: head(19),
              ),
            ),
            const SizedBox(width: 8),
            t.image == null
                ? const Pill('نص بس')
                : const Pill(
                    'معاه صورة',
                    color: sky,
                    textColor: navy,
                    icon: 'img',
                  ),
          ],
        ),
        if (t.body.isNotEmpty) ...[
          const SizedBox(height: 5),
          Text(
            t.body,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: body(15, color: muted, height: 1.6),
          ),
        ],
        Row(
          children: [
            TextButton.icon(
              onPressed: () => go(context, EditTextPage(template: t)),
              icon: ic('edit', size: 19, color: green),
              label: Text('تعديل', style: body(14, color: green, weight: 600)),
            ),
            TextButton.icon(
              onPressed: () async {
                if (await confirm(
                  context,
                  'تحذف "${t.title}"؟',
                  'النص هيتحذف من المكتبة، والحملات القديمة هتفضل زي ما هي.',
                  'احذف',
                  danger: true,
                )) {
                  await repo.deleteTemplate(t.id);
                }
              },
              icon: ic('trash', size: 19, color: roseInk),
              label: Text('حذف', style: body(14, color: roseInk, weight: 600)),
            ),
          ],
        ),
      ],
    ),
  );
}

const _stopLine = 'لو مش حابب الرسايل دي توصلك، رد بكلمة: توقف';

class EditTextPage extends StatefulWidget {
  const EditTextPage({super.key, this.template});
  final Template? template;

  @override
  State<EditTextPage> createState() => _EditTextPageState();
}

class _EditTextPageState extends State<EditTextPage> {
  late final _title = TextEditingController(text: widget.template?.title);
  late final _body = TextEditingController(text: widget.template?.body);
  late String? _image = widget.template?.image;

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  bool get _changed =>
      _title.text.trim() != (widget.template?.title ?? '') ||
      _body.text.trim() != (widget.template?.body ?? '') ||
      _image != widget.template?.image;

  Future<void> _save() async {
    final title = _title.text.trim(), text = _body.text.trim();
    if (title.isEmpty) return say(context, 'اكتب اسم للنص');
    if (text.isEmpty && _image == null) {
      return say(context, 'اكتب الرسالة الأول');
    }
    await repo.saveTemplate(
      id: widget.template?.id,
      title: title,
      body: text,
      image: _image,
    );
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _pick() async {
    final x = await pickMessageImage(context);
    if (x != null && mounted) setState(() => _image = x);
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (didPop, _) async {
      if (didPop) return;
      if (!_changed ||
          await confirm(
            context,
            'تخرج من غير حفظ؟',
            'التعديلات اللي عملتها هتضيع.',
            'اخرج',
            danger: true,
          )) {
        if (context.mounted) Navigator.of(context).pop();
      }
    },
    child: AppPage(
      title: widget.template == null ? 'نص جديد' : 'تعديل النص',
      bottom: BigButton('احفظ النص', _save, icon: 'check'),
      children: [
        Text('اسم النص', style: body(14, color: muted)),
        const SizedBox(height: 6),
        TextField(
          controller: _title,
          style: body(16),
          decoration: fieldDecoration(hint: 'مثال: مواعيد الشهر'),
        ),
        const SizedBox(height: 16),
        Text('الرسالة', style: body(14, color: muted)),
        const SizedBox(height: 6),
        TextField(
          controller: _body,
          minLines: 6,
          maxLines: 14,
          style: body(16, height: 1.75),
          decoration: fieldDecoration(hint: 'اكتب رسالتك هنا'),
        ),
        const SizedBox(height: 16),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: Tile(
            onTap: () {
              if (_body.text.contains(_stopLine)) {
                return say(context, 'السطر موجود بالفعل');
              }
              _body.text = '${_body.text.trimRight()}\n$_stopLine'.trim();
            },
            color: mint,
            radius: BorderRadius.circular(24),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                ic('plus', size: 19, color: mintInk, w: 2.6),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    'ضيف سطر "رد بكلمة توقف"',
                    style: body(14, color: mintInk, weight: 600),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Tile(
          onTap: _image == null ? _pick : null,
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              if (_image == null)
                Container(
                  width: 64,
                  height: 64,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: mint,
                    borderRadius: arch(32),
                  ),
                  child: ic('img', size: 28, color: green),
                )
              else
                MessageImage(_image!, width: 84, height: 84),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  _image == null ? 'ضيف صورة للرسالة' : 'صورة الرسالة',
                  style: body(15, weight: 600),
                ),
              ),
              if (_image != null) ...[
                TextButton(
                  onPressed: _pick,
                  child: Text(
                    'تغيير',
                    style: body(14, color: green, weight: 600),
                  ),
                ),
                PlainIcon(
                  'trash',
                  'شيل الصورة',
                  () => setState(() => _image = null),
                  color: roseInk,
                ),
              ],
            ],
          ),
        ),
      ],
    ),
  );
}
