import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../data/models.dart';
import '../phone/countries.dart';
import '../services/fx.dart';
import '../services/phonebook.dart';
import 'compose.dart';
import 'format.dart';
import 'theme.dart';

/// Makes sure that the app may use the contacts, and explains a refusal.
Future<bool> _access(BuildContext context) async {
  final access = await phoneBook.access();
  if (access == ContactsAccess.granted) return true;
  if (!context.mounted) return false;
  if (access == ContactsAccess.denied) {
    say(context, 'لازم توافق على إذن جهات الاتصال عشان أقدر أكمل');
  } else if (await confirm(
    context,
    'إذن جهات الاتصال مقفول',
    'افتح الإعدادات، وبعدها الأذونات، واسمح بجهات الاتصال.',
    'افتح الإعدادات',
  )) {
    await phoneBook.openSettings();
  }
  return false;
}

/// Drops the ones the user has since removed or renamed in the phone itself.
Future<void> _refresh() async {
  try {
    if (!await phoneBook.allowed()) return;
    final gone = await phoneBook.gone(await repo.savedNames());
    if (gone.isNotEmpty) await repo.dropFromPhonebook(gone);
  } on PlatformException {
    // The list then stays as it was last known.
  }
}

/// Removes from the phone's contacts, and offers to undo.
Future<void> _remove(BuildContext context, Map<String, String> names) async {
  if (!await _access(context)) return;
  try {
    await phoneBook.remove(names);
    await repo.dropFromPhonebook(names.keys);
  } on PlatformException {
    if (context.mounted) say(context, 'مقدرتش أمسح، جرّب تاني');
    return;
  }
  fx.play(Sound.removed);
  if (!context.mounted) return;
  say(
    context,
    names.length == 1
        ? '${names.values.single} اتمسح من جهات الاتصال'
        : '${numbers(names.length)} اتمسحوا من جهات الاتصال',
    action: SnackBarAction(
      label: 'رجّع',
      textColor: amber,
      onPressed: () => _put(names),
    ),
  );
}

/// Returns how many the user already had.
Future<int> _put(Map<String, String> names) async {
  final own = await phoneBook.save(names);
  await repo.addToPhonebook({
    for (final e in names.entries) e.key: own.contains(e.key) ? null : e.value,
  });
  fx.play(Sound.saved);
  return own.length;
}

/// Saves a group's numbers under an automatic name, and removes any of them.
class SaveContactsPage extends StatefulWidget {
  const SaveContactsPage(this.groupId, {super.key, this.thenCampaign = false});
  final int groupId;
  final bool thenCampaign;

  @override
  State<SaveContactsPage> createState() => _SaveContactsPageState();
}

class _SaveContactsPageState extends State<SaveContactsPage> {
  static const _marks = ['🌟', '💚', '🎓', '📚', '🛒', '🔔', '📞', '🔥', ''];

  final _name = TextEditingController();
  var _mark = _marks.first;
  var _busy = false;
  var _naming = false;

  String get _key => 'alias_${widget.groupId}';
  String get _alias =>
      [_mark, _name.text.trim()].where((s) => s.isNotEmpty).join(' ');

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    final last = await repo.setting(_key);
    if (last != null) {
      final [mark as String, name as String] = jsonDecode(last) as List;
      _mark = mark;
      _name.text = name;
    } else {
      _name.text = (await repo.group(widget.groupId))?.name ?? '';
    }
    if (mounted) setState(() {});
    await _refresh();
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save(List<Contact> left) async {
    if (_busy) return;
    if (_alias.isEmpty) return say(context, 'اختار علامة أو اكتب اسم');
    FocusScope.of(context).unfocus();
    if (!await _access(context) || !mounted) return;
    setState(() => _busy = true);
    try {
      await repo.setSetting(_key, jsonEncode([_mark, _name.text.trim()]));
      final own = await _put(
        await repo.aliasNames(_alias, left.map((c) => c.phone)),
      );
      _naming = false;
      if (mounted) {
        say(
          context,
          own == 0
              ? 'اتسجلوا في جهات الاتصال'
              : own == 1
              ? 'فيه رقم كان عندك من قبل، فسبته باسمه'
              : '${numbers(own)} كانوا عندك من قبل، فسبتهم بأساميهم',
        );
      }
    } on PlatformException {
      if (mounted) say(context, 'مقدرتش أحفظ في جهات الاتصال، جرّب تاني');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Live<(Group?, List<Contact>)>(
    load: () async =>
        (await repo.group(widget.groupId), await repo.contacts(widget.groupId)),
    builder: (context, data) {
      final (g, contacts) = data;
      if (g == null) return const Scaffold();
      final left = contacts.where((c) => !c.inPhone && !c.blocked).toList();
      final ours = {
        for (final c in contacts)
          if (c.savedAs != null) c.phone: c.savedAs!,
      };
      void campaign() => replaceWith(context, ComposePage(g.id));
      return AppPage(
        title: 'جهات الاتصال',
        subtitle: g.name,
        bottom: left.isEmpty
            ? widget.thenCampaign
                  ? BigButton('كمّل للحملة', campaign, icon: 'flag')
                  : null
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  BigButton(
                    _busy
                        ? 'بسجّل ${numbers(left.length)}'
                        : 'سجّل ${numbers(left.length)} على موبايلك',
                    () => _save(left),
                    icon: 'user',
                    busy: _busy,
                  ),
                  if (widget.thenCampaign)
                    TextButton(
                      onPressed: _busy ? null : campaign,
                      child: Text(
                        'ابدأ الحملة من غير تسجيل',
                        style: body(15, weight: 600, color: muted),
                      ),
                    ),
                ],
              ),
        children: [
          // Once some are saved this keeps one height, so that the list
          // does not jump when a number is removed.
          ours.isEmpty || _naming ? _aliasCard() : _aliasRow(),
          const SizedBox(height: 14),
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
                  _SavedRow(
                    c.phone,
                    c.savedAs ??
                        (c.inPhone
                            ? 'عندك من قبل باسمه'
                            : c.blocked
                            ? 'لا تراسلني'
                            : countryName(c.iso)),
                    inPhone: c.inPhone,
                    onRemove: c.savedAs == null
                        ? null
                        : () => _remove(context, {c.phone: c.savedAs!}),
                  ),
                ],
              ],
            ),
          ),
          if (ours.length > 1) _RemoveAll(ours),
        ],
      );
    },
  );

  Widget _aliasRow() => Row(
    children: [
      Text('الاسم المستعار', style: body(14, color: muted)),
      const SizedBox(width: 8),
      Expanded(
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          child: Pill(_alias),
        ),
      ),
      TextButton(
        onPressed: () => setState(() => _naming = true),
        child: Text('غيّره للجداد', style: body(14, weight: 600, color: green)),
      ),
    ],
  );

  Widget _aliasCard() => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(26),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('هسمّيهم إيه؟', style: head(19)),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final m in _marks)
              Semantics(
                selected: m == _mark,
                child: Tile(
                  onTap: () => setState(() => _mark = m),
                  color: m == _mark ? forest : ground,
                  radius: arch(24, 14),
                  child: SizedBox(
                    width: m.isEmpty ? 112 : 50,
                    height: 50,
                    child: Center(
                      child: Text(
                        m.isEmpty ? 'من غير علامة' : m,
                        style: m.isEmpty
                            ? body(
                                13,
                                color: m == _mark ? Colors.white : ink,
                                weight: 500,
                              )
                            : const TextStyle(fontSize: 23),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _name,
          style: body(16),
          maxLength: 30,
          decoration: fieldDecoration(hint: 'مثال: عميل')
              .copyWith(counterText: ''),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 12),
        FutureBuilder(
          future: repo.aliasNames(_alias, const ['1', '2']),
          builder: (_, names) => Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text('هيظهروا كده', style: body(13, color: muted)),
              for (final n in names.data?.values ?? const <String>[]) Pill(n),
            ],
          ),
        ),
      ],
    ),
  );
}

/// Everyone this app has added to the phone, from any group.
class SavedContactsPage extends StatefulWidget {
  const SavedContactsPage({super.key});

  @override
  State<SavedContactsPage> createState() => _SavedContactsPageState();
}

class _SavedContactsPageState extends State<SavedContactsPage> {
  @override
  void initState() {
    super.initState();
    _refresh();
  }

  @override
  Widget build(BuildContext context) => Live<Map<String, String>>(
    load: repo.savedNames,
    builder: (context, names) => AppPage(
      title: 'المتسجلين على موبايلك',
      subtitle: names.isEmpty ? null : numbers(names.length),
      children: names.isEmpty
          ? const [
              Empty('مفيش أرقام متسجلة', 'افتح أي جروب ودوس على جهات الاتصال.'),
            ]
          : [
              Container(
                padding: const EdgeInsets.fromLTRB(4, 4, 16, 4),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Column(
                  children: [
                    for (final (i, e) in names.entries.indexed) ...[
                      if (i > 0) const Divider(height: 1, color: line),
                      _SavedRow(
                        e.key,
                        e.value,
                        inPhone: true,
                        onRemove: () => _remove(context, {e.key: e.value}),
                      ),
                    ],
                  ],
                ),
              ),
              if (names.length > 1) _RemoveAll(names),
            ],
    ),
  );
}

class _SavedRow extends StatelessWidget {
  const _SavedRow(
    this.phone,
    this.name, {
    required this.inPhone,
    required this.onRemove,
  });
  final String phone;
  final String name;
  final bool inPhone;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(minHeight: 62),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: onRemove == null
                    ? body(13, color: muted)
                    : body(16, weight: 600),
              ),
              Phone(phone, style: body(15, color: muted, weight: 500)),
            ],
          ),
        ),
        if (inPhone) ic('check', size: 20, color: green, w: 2.6),
        if (onRemove != null)
          PlainIcon('trash', 'امسحه من جهات الاتصال', onRemove!, color: roseInk)
        else
          const SizedBox(width: 12),
      ],
    ),
  );
}

class _RemoveAll extends StatelessWidget {
  const _RemoveAll(this.names);
  final Map<String, String> names;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 14),
    child: BigButton(
      'امسح الكل من جهات الاتصال',
      () async {
        if (await confirm(
              context,
              'تمسح ${numbers(names.length)}؟',
              'هيتمسحوا من جهات اتصال موبايلك، وهيفضلوا في التطبيق. '
                  'الأسماء اللي إنت مسجلها بنفسك مش هتتلمس.',
              'امسح',
              danger: true,
            ) &&
            context.mounted) {
          await _remove(context, names);
        }
      },
      icon: 'trash',
      color: rose,
      textColor: roseInk,
      height: 52,
      size: 16,
    ),
  );
}
