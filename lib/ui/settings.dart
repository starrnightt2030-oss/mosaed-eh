import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phone_numbers_parser/phone_numbers_parser.dart';

import '../app.dart';
import '../phone/countries.dart';
import '../services/files.dart';
import '../services/sender.dart';
import 'format.dart';
import 'theme.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) => Live<(String, IsoCode, List<String>)>(
    load: () async => (
      await repo.setting('whatsapp') ?? WhatsAppApp.regular.name,
      await defaultCountry(),
      await repo.blocklist(),
    ),
    builder: (context, data) {
      final (app, country, blocked) = data;
      return AppPage(
        title: 'الإعدادات',
        children: [
          _card([
            Text('ابعت من', style: head(18)),
            const SizedBox(height: 10),
            Row(
              children: [
                for (final (i, a) in WhatsAppApp.values.indexed) ...[
                  if (i > 0) const SizedBox(width: 8),
                  Expanded(
                    child: Semantics(
                      selected: app == a.name,
                      child: BigButton(
                        a.label,
                        () => repo.setSetting('whatsapp', a.name),
                        color: app == a.name ? green : ground,
                        textColor: app == a.name ? Colors.white : ink,
                        height: 52,
                        size: 16,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ]),
          const SizedBox(height: 16),
          _card([
            _row(
              'globe',
              'الدولة الأساسية',
              'للأرقام المكتوبة من غير كود',
              countryName(country.name),
              () => _country(context),
            ),
            const Divider(height: 17, color: line),
            _row(
              'save',
              'نسخة احتياطية',
              'الجروبات والنصوص والحملات',
              'احفظ',
              () => _backup(context),
            ),
            const Divider(height: 17, color: line),
            _row(
              'up',
              'استرجاع نسخة',
              'من ملف محفوظ عندك',
              'اختار',
              () => _restore(context),
            ),
          ]),
          const SizedBox(height: 16),
          _card([
            Row(
              children: [
                Expanded(child: Text('لا تراسلني', style: head(18))),
                if (blocked.isNotEmpty)
                  Pill(
                    numbers(blocked.length),
                    color: rose,
                    textColor: roseInk,
                    icon: 'block',
                  ),
              ],
            ),
            Text(
              blocked.isEmpty
                  ? 'لو حد طلب ما تبعتلوش، ضيفه من خيارات الرقم في الجروب.'
                  : 'الأرقام دي مستبعدة من كل الحملات.',
              style: body(13, color: muted),
            ),
            for (final p in blocked)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: Phone(p, style: body(16, weight: 500)),
                      ),
                    ),
                    _small('رجّعه', () => repo.setBlocked(p, false)),
                  ],
                ),
              ),
          ]),
        ],
      );
    },
  );

  Widget _card(List<Widget> children) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(26),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: children,
    ),
  );

  Widget _small(String text, VoidCallback onTap) => Tile(
    onTap: onTap,
    color: ground,
    radius: BorderRadius.circular(22),
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
    child: Text(text, style: body(14, weight: 600)),
  );

  Widget _row(
    String icon,
    String title,
    String sub,
    String action,
    VoidCallback onTap,
  ) => Row(
    children: [
      Container(
        width: 42,
        height: 46,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: mint, borderRadius: arch(21, 12)),
        child: ic(icon, size: 22, color: green),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: body(16, weight: 600)),
            Text(sub, style: body(13, color: muted)),
          ],
        ),
      ),
      const SizedBox(width: 8),
      _small(action, onTap),
    ],
  );

  Future<void> _country(BuildContext context) async {
    final all = defaultCountryChoices;
    final i = await pickFrom(context, 'الدولة الأساسية', [
      for (final c in all) ('', countryName(c.name)),
    ]);
    if (i != null) await repo.setSetting('country', all[i].name);
  }

  Future<void> _backup(BuildContext context) async {
    try {
      final d = DateTime.now();
      final saved = await FilePicker.saveFile(
        fileName: 'mosaed-eh-${d.year}-${d.month}-${d.day}.zip',
        bytes: await makeBackup(repo),
        mimeType: 'application/zip',
      );
      if (saved != null && context.mounted) say(context, 'النسخة اتحفظت');
    } catch (_) {
      if (context.mounted) say(context, 'مقدرتش أحفظ النسخة، جرّب مكان تاني');
    }
  }

  Future<void> _restore(BuildContext context) async {
    try {
      final file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: ['zip'],
      );
      if (file == null || !context.mounted) return;
      if (!await confirm(
        context,
        'تسترجع النسخة دي؟',
        'كل اللي على التطبيق دلوقتي هيتبدل باللي في الملف.',
        'استرجع',
        danger: true,
      )) {
        return;
      }
      await restoreBackup(repo, await file.readAsBytes());
      if (context.mounted) say(context, 'النسخة رجعت');
    } catch (_) {
      if (context.mounted) {
        say(context, 'الملف ده مش نسخة سليمة، ومفيش حاجة اتغيرت');
      }
    }
  }
}
