import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../data/models.dart';
import '../phone/countries.dart';
import '../phone/extractor.dart';
import '../services/files.dart';
import 'compose.dart';
import 'extract.dart';
import 'contacts.dart';
import 'format.dart';
import 'send.dart';
import 'theme.dart';

class GroupsPage extends StatelessWidget {
  const GroupsPage({super.key});

  @override
  Widget build(BuildContext context) => Live<List<Group>>(
    load: repo.groups,
    builder: (context, groups) => AppPage(
      title: 'الجروبات',
      subtitle: groups.isEmpty
          ? null
          : '${count(groups.length, 'جروب واحد', 'جروبين', 'جروبات', 'جروب')}، '
                '${numbers(groups.fold(0, (a, g) => a + g.contacts))}',
      action: ArchButton(
        'plus',
        'جروب جديد',
        () => go(context, const ExtractPage()),
        color: amber,
      ),
      children: [
        if (groups.isEmpty)
          const Empty('مفيش جروبات لسه', 'دوس على + واختار صورة فيها أرقام.'),
        for (final g in groups) ...[
          _row(context, g),
          const SizedBox(height: 11),
        ],
      ],
    ),
  );

  Widget _row(BuildContext context, Group g) {
    final (Color bg, Color fg, Widget pill, String extra) = switch (g) {
      _ when g.activeCampaign != null => (
        honey,
        honeyInk,
        const Pill('شغالة', color: honey, textColor: honeyInk),
        g.activeLeft == 0 ? '، خلصت الأرقام' : '، باقي ${g.activeLeft}',
      ),
      _ when g.lastDone != null => (
        mint,
        green,
        const Pill('تمت', icon: 'check'),
        '، حملة ${shortDate(g.lastDone!)}',
      ),
      _ => (sky, navy, const Pill('جديد', color: sky, textColor: navy), ''),
    };
    return Tile(
      onTap: () => go(context, GroupPage(g.id)),
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Container(
            width: 56,
            height: 62,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: bg, borderRadius: arch(28)),
            child: ic('people', size: 28, color: fg),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  g.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: head(19),
                ),
                Text(
                  '${numbers(g.contacts)}$extra',
                  style: body(14, color: muted),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          pill,
        ],
      ),
    );
  }
}

class GroupPage extends StatelessWidget {
  const GroupPage(this.id, {super.key});
  final int id;

  @override
  Widget build(BuildContext context) => Live<(Group?, List<Contact>)>(
    load: () async => (await repo.group(id), await repo.contacts(id)),
    builder: (context, data) {
      final (g, contacts) = data;
      if (g == null) return const Scaffold();
      return AppPage(
        title: g.name,
        subtitle: numbers(contacts.length),
        action: ArchButton('dots', 'خيارات الجروب', () => _menu(context, g)),
        bottom: g.activeCampaign != null
            ? BigButton(
                'كمّل الحملة الشغالة',
                () => go(context, SendPage(g.activeCampaign!)),
                icon: 'flag',
              )
            : BigButton(
                'ابدأ حملة جديدة',
                contacts.any((c) => !c.blocked)
                    ? () => go(
                        context,
                        contacts.any((c) => !c.blocked && !c.inPhone)
                            ? SaveContactsPage(g.id, thenCampaign: true)
                            : ComposePage(g.id),
                      )
                    : null,
                icon: 'flag',
              ),
        children: [
          Row(
            children: [
              _action(
                'صور تانية',
                'img',
                () => go(context, ExtractPage(groupId: g.id)),
              ),
              const SizedBox(width: 10),
              _action('رقم بإيدي', 'plus', () => _addNumber(context)),
              const SizedBox(width: 10),
              _action(
                'ملف Excel',
                'file',
                contacts.isEmpty ? null : () => _export(context, g, contacts),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (contacts.isNotEmpty) _phonebook(context, g, contacts),
          const SizedBox(height: 14),
          if (contacts.isEmpty)
            const Empty('الجروب فاضي', 'ضيف أرقام من صورة أو اكتبها بإيدك.')
          else
            Container(
              padding: const EdgeInsets.fromLTRB(4, 4, 16, 4),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(24),
              ),
              child: Column(
                children: [
                  for (final (i, c) in contacts.indexed) ...[
                    if (i > 0) const Divider(height: 1, color: line),
                    _contact(context, c),
                  ],
                ],
              ),
            ),
        ],
      );
    },
  );

  Widget _action(String text, String icon, VoidCallback? onTap) => Expanded(
    child: Tile(
      onTap: onTap,
      radius: BorderRadius.circular(20),
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        children: [
          ic(icon, color: onTap == null ? muted : green),
          const SizedBox(height: 5),
          Text(
            text,
            style: body(14, weight: 500, color: onTap == null ? muted : ink),
          ),
        ],
      ),
    ),
  );

  Widget _phonebook(BuildContext context, Group g, List<Contact> contacts) {
    final able = contacts.where((c) => !c.blocked);
    final saved = able.where((c) => c.inPhone).length;
    return Tile(
      onTap: () => go(context, SaveContactsPage(g.id)),
      color: forest,
      radius: BorderRadius.circular(22),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 48,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: forestLight,
              borderRadius: arch(22, 12),
            ),
            child: ic('user', color: live),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('جهات الاتصال', style: head(18, color: Colors.white)),
                Text(
                  saved == 0
                      ? 'احفظهم على موبايلك بأسماء تلقائية'
                      : 'متسجل $saved من ${able.length}',
                  style: body(13, color: paleGreen),
                ),
              ],
            ),
          ),
          ic('go', size: 20, color: Colors.white, w: 2.4),
        ],
      ),
    );
  }

  Widget _contact(BuildContext context, Contact c) => Row(
    children: [
      Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 7),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Phone(c.phone),
              Text(
                c.savedAs ?? countryName(c.iso),
                style: body(13, color: muted),
              ),
            ],
          ),
        ),
      ),
      if (c.blocked) const Pill('لا تراسلني', color: rose, textColor: roseInk),
      PlainIcon('dots', 'خيارات الرقم', () async {
        final pick = await pickFrom(context, isolatedPhone(c.phone), [
          c.blocked
              ? ('check', 'رجّعه للحملات')
              : ('block', 'لا تراسلني: استبعده من كل الحملات'),
          ('trash', 'احذفه من الجروب'),
        ]);
        if (pick == 0) await repo.setBlocked(c.phone, !c.blocked);
        if (pick == 1) await repo.deleteContact(c.id);
      }),
    ],
  );

  Future<void> _addNumber(BuildContext context) async {
    final country = await defaultCountry();
    if (!context.mounted) return;
    final text = await ask(
      context,
      'رقم جديد',
      'ضيف',
      phone: true,
      check: (t) {
        final p = parseNumber(t, country);
        return p.quality == NumberQuality.invalid ? p.note : null;
      },
    );
    if (text == null) return;
    final p = parseNumber(text, country);
    final added = await repo.addContacts(id, {p.e164: p.iso?.name});
    if (added == 0 && context.mounted) say(context, 'الرقم ده موجود في الجروب');
  }

  Future<void> _export(
    BuildContext context,
    Group g,
    List<Contact> contacts,
  ) async {
    try {
      final saved = await FilePicker.saveFile(
        fileName: '${g.name.replaceAll(RegExp(r'[\\/:*?"<>|]'), '-')}.xlsx',
        bytes: contactsToXlsx(contacts),
        mimeType:
            'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
      );
      if (saved != null && context.mounted) say(context, 'الملف اتحفظ');
    } catch (_) {
      if (context.mounted) say(context, 'مقدرتش أحفظ الملف، جرّب مكان تاني');
    }
  }

  Future<void> _menu(BuildContext context, Group g) async {
    final pick = await pickFrom(context, g.name, [
      ('edit', 'غيّر الاسم'),
      ('trash', 'احذف الجروب'),
    ]);
    if (!context.mounted) return;
    if (pick == 0) {
      final name = await ask(context, 'اسم الجروب', 'احفظ', initial: g.name);
      if (name != null) await repo.renameGroup(g.id, name);
    } else if (pick == 1 &&
        await confirm(
          context,
          'تحذف ${g.name}؟',
          'هيتحذف الجروب وأرقامه وكل حملاته، ومش هينفع يرجعوا.',
          'احذف',
          danger: true,
        )) {
      if (context.mounted) Navigator.of(context).pop();
      await repo.deleteGroup(g.id);
    }
  }
}
