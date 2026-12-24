import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../data/models.dart';
import 'format.dart';
import 'send.dart';
import 'theme.dart';

/// Picks an image and keeps the app's own copy. Returns its stored name.
Future<String?> pickMessageImage(BuildContext context) async {
  try {
    final x = await ImagePicker().pickImage(source: ImageSource.gallery);
    return x == null ? null : await repo.importImage(x.path);
  } catch (_) {
    if (context.mounted) say(context, 'مقدرتش أفتح الصورة، جرّب تاني');
    return null;
  }
}

class ComposePage extends StatefulWidget {
  const ComposePage(this.groupId, {super.key});
  final int groupId;

  @override
  State<ComposePage> createState() => _ComposePageState();
}

class _ComposePageState extends State<ComposePage> {
  final _body = TextEditingController();
  String? _image;
  int? _template;
  var _busy = false;

  @override
  void dispose() {
    _body.dispose();
    super.dispose();
  }

  void _use(Template? t) => setState(() {
    _template = t?.id;
    _body.text = t?.body ?? '';
    _image = t?.image;
  });

  Future<void> _saveText() async {
    final name = await ask(context, 'اسم النص', 'احفظ');
    if (name == null) return;
    await repo.saveTemplate(
      title: name,
      body: _body.text.trim(),
      image: _image,
    );
    if (mounted) say(context, 'اتحفظ في النصوص');
  }

  Future<void> _start() async {
    if (_body.text.trim().isEmpty && _image == null) {
      return say(context, 'اكتب الرسالة أو اختار صورة الأول');
    }
    setState(() => _busy = true);
    try {
      final id = await repo.startCampaign(
        widget.groupId,
        _body.text.trim(),
        _image,
      );
      if (mounted) replaceWith(context, SendPage(id));
    } on StateError {
      if (mounted) {
        setState(() => _busy = false);
        say(context, 'فيه حملة شغالة في الجروب ده، خلّصها الأول');
      }
    }
  }

  @override
  Widget build(BuildContext context) =>
      Live<(Group?, List<Contact>, List<Template>)>(
        load: () async => (
          await repo.group(widget.groupId),
          await repo.contacts(widget.groupId),
          await repo.templates(),
        ),
        builder: (context, data) {
          final (g, contacts, templates) = data;
          final blocked = contacts.where((c) => c.blocked).length;
          final n = contacts.length - blocked;
          return AppPage(
            title: 'جهّز الرسالة',
            subtitle: 'حملة ${g?.name ?? ''}',
            bottom: BigButton(
              'ابدأ الحملة لـ ${numbers(n)}',
              n == 0 ? null : _start,
              icon: 'go',
              busy: _busy,
            ),
            children: [
              if (templates.isNotEmpty) ...[
                Text('من النصوص المحفوظة', style: head(18)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final t in templates)
                      Choice(t.title, _template == t.id, () => _use(t)),
                    Choice('رسالة جديدة', _template == null, () => _use(null)),
                  ],
                ),
                const SizedBox(height: 14),
              ],
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFDDEFE3),
                  borderRadius: BorderRadius.circular(28),
                ),
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.only(
                          topLeft: Radius.circular(22),
                          topRight: Radius.circular(6),
                          bottomLeft: Radius.circular(22),
                          bottomRight: Radius.circular(22),
                        ),
                      ),
                      child: Column(
                        children: [
                          if (_image != null) MessageImage(_image!),
                          TextField(
                            controller: _body,
                            minLines: 5,
                            maxLines: 12,
                            style: body(16, height: 1.7),
                            decoration: InputDecoration(
                              border: InputBorder.none,
                              contentPadding: const EdgeInsets.all(8),
                              hintText: 'اكتب رسالتك هنا',
                              hintStyle: body(16, color: muted),
                            ),
                            onChanged: (_) => setState(() {}),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    BigButton(
                      _image == null
                          ? 'ضيف صورة للرسالة'
                          : 'شيل الصورة وابعت نص بس',
                      () async {
                        if (_image != null) {
                          return setState(() => _image = null);
                        }
                        final x = await pickMessageImage(context);
                        if (x != null && mounted) setState(() => _image = x);
                      },
                      icon: 'img',
                      color: Colors.white,
                      height: 48,
                      size: 16,
                    ),
                  ],
                ),
              ),
              if (_template == null && _body.text.trim().isNotEmpty)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton.icon(
                    onPressed: _saveText,
                    icon: ic('save', size: 19, color: green),
                    label: Text(
                      'احفظها في النصوص',
                      style: body(14, color: green, weight: 600),
                    ),
                  ),
                ),
              if (_image != null) ...[
                const SizedBox(height: 12),
                _note(
                  'img',
                  green,
                  'النص بيتبعت الأول، وبعدها تبعت الصورة من زرار تاني لكل رقم.',
                ),
              ],
              if (blocked > 0) ...[
                const SizedBox(height: 12),
                _note(
                  'block',
                  roseInk,
                  '${numbers(blocked)} في "لا تراسلني" ومش هيتبعتله.',
                ),
              ],
            ],
          );
        },
      );

  Widget _note(String icon, Color color, String text) => Row(
    children: [
      ic(icon, size: 21, color: color),
      const SizedBox(width: 10),
      Expanded(
        child: Text(text, style: body(14, color: muted)),
      ),
    ],
  );
}

class MessageImage extends StatelessWidget {
  const MessageImage(this.name, {super.key, this.width, this.height = 150});
  final String name;
  final double? width;
  final double height;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(16),
    child: Image.file(
      repo.imageFile(name),
      width: width ?? double.infinity,
      height: height,
      cacheWidth: 900,
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => Container(
        width: width ?? double.infinity,
        height: height,
        color: line,
        alignment: Alignment.center,
        child: ic('img', color: muted),
      ),
    ),
  );
}
