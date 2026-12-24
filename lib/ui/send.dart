import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../data/models.dart';
import '../phone/countries.dart';
import '../services/fx.dart';
import '../services/sender.dart';
import 'compose.dart';
import 'effects.dart';
import 'format.dart';
import 'theme.dart';

/// Runs [action] with the WhatsApp to use, and explains a failure.
Future<bool> withWhatsApp(
  BuildContext context,
  Future<void> Function(WhatsAppApp) action,
) async {
  try {
    final app = await whatsApp();
    if (app == null) throw PlatformException(code: 'not_found');
    await action(app);
    return true;
  } on PlatformException catch (e) {
    if (context.mounted) {
      say(
        context,
        e.code == 'not_found'
            ? 'واتساب مش موجود على الموبايل ده'
            : 'مقدرتش أفتح واتساب، جرّب تاني',
      );
    }
    return false;
  }
}

(Color, Color) statusColors(SendStatus s) => switch (s) {
  SendStatus.delivered => (mint, mintInk),
  SendStatus.sent => (sky, navy),
  SendStatus.failed => (rose, roseInk),
  SendStatus.opened => (honey, honeyInk),
  SendStatus.pending => (ground, muted),
};

class StatusPill extends StatelessWidget {
  const StatusPill(this.status, {super.key});
  final SendStatus status;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = statusColors(status);
    return Pill(
      status.label,
      color: bg,
      textColor: fg,
      icon: switch (status) {
        SendStatus.delivered => 'dbl',
        SendStatus.sent => 'check',
        SendStatus.failed => 'x',
        _ => null,
      },
    );
  }
}

/// The next number: one whose chat is already open, else the ones not tried
/// yet, else those put off for later.
Recipient? nextRecipient(List<Recipient> all) {
  final waiting = all.where((r) => r.waiting && !r.blocked).toList()
    ..sort((a, b) {
      final open =
          (b.status == SendStatus.opened ? 1 : 0) -
          (a.status == SendStatus.opened ? 1 : 0);
      if (open != 0) return open;
      final later = (a.updatedAt ?? 0).compareTo(b.updatedAt ?? 0);
      return later != 0 ? later : a.id - b.id;
    });
  return waiting.firstOrNull;
}

class SendPage extends StatefulWidget {
  const SendPage(this.campaignId, {super.key});
  final int campaignId;

  @override
  State<SendPage> createState() => _SendPageState();
}

class _SendPageState extends State<SendPage> {
  var _busy = false;

  Future<void> _guard(Future<void> Function() action) async {
    if (_busy) return;
    _busy = true;
    try {
      await action();
    } finally {
      _busy = false;
    }
  }

  Future<void> _open(Campaign c, Recipient r) => _guard(() async {
    if (await withWhatsApp(
      context,
      (app) => sender.openChat(app, r.phone, c.body),
    )) {
      await repo.setStatus(r.id, SendStatus.opened);
    }
  });

  Future<void> _shareImage(Campaign c) => _guard(() async {
    final file = repo.imageFile(c.image!);
    if (!await file.exists()) {
      if (mounted) say(context, 'الصورة مش موجودة');
      return;
    }
    if (mounted) {
      await withWhatsApp(context, (app) => sender.shareImage(app, file.path));
    }
  });

  Future<void> _mark(Recipient r, SendStatus s) => _guard(() async {
    switch (s) {
      case SendStatus.delivered:
        fx.play(Sound.delivered);
      case SendStatus.sent:
        fx.play(Sound.sent);
      case SendStatus.failed:
        fx.play(Sound.failed);
      case _:
    }
    await repo.setStatus(r.id, s);
  });

  Future<void> _finish(CampaignSummary s) async {
    if (s.left > 0 &&
        !await confirm(
          context,
          'لسه باقي ${numbers(s.left)}',
          'لو أنهيت الحملة دلوقتي، الأرقام دي مش هيتبعتلها.',
          'إنهاء الحملة',
          danger: true,
        )) {
      return;
    }
    await repo.finishCampaign(widget.campaignId);
    fx.play(Sound.done);
    if (mounted) {
      replaceWith(context, DonePage(widget.campaignId, celebrate: true));
    }
  }

  @override
  Widget build(BuildContext context) =>
      Live<(CampaignSummary?, List<Recipient>)>(
        load: () async => (
          await repo.summary(widget.campaignId),
          await repo.recipients(widget.campaignId),
        ),
        builder: (context, data) {
          final (s, all) = data;
          if (s == null) return const Scaffold();
          final c = s.campaign;
          final r = nextRecipient(all);
          final recent = all.where((x) => !x.waiting).toList()
            ..sort((a, b) => (b.updatedAt ?? 0).compareTo(a.updatedAt ?? 0));
          return AppPage(
            title: 'حملة ${s.groupName}',
            bottom: r == null
                ? BigButton('إنهاء الحملة', () => _finish(s), icon: 'check')
                : Row(
                    children: [
                      Expanded(
                        child: Text(
                          'علامتين صح في واتساب\nيعني الرسالة وصلت.',
                          style: body(13, color: muted),
                        ),
                      ),
                      const SizedBox(width: 12),
                      SizedBox(
                        width: 156,
                        child: BigButton(
                          'إنهاء الحملة',
                          () => _finish(s),
                          color: ink,
                          textColor: Colors.white,
                          height: 54,
                          size: 17,
                        ),
                      ),
                    ],
                  ),
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'خلصت ${s.handled} من ${s.total}',
                      style: body(14, color: muted),
                    ),
                  ),
                  Text('باقي ${s.left}', style: body(14, color: muted)),
                ],
              ),
              const SizedBox(height: 8),
              Bar(s.progress, height: 12),
              const SizedBox(height: 14),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 260),
                child: KeyedSubtree(
                  key: ValueKey(r?.id),
                  child: r == null ? _allDone() : _current(c, r),
                ),
              ),
              const SizedBox(height: 14),
              Tile(
                onTap: () => go(context, RecipientsPage(widget.campaignId)),
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(child: Text('آخر الأرقام', style: head(17))),
                        Text(
                          'شوف الكل',
                          style: body(14, color: green, weight: 600),
                        ),
                        ic('go', size: 18, color: green, w: 2.4),
                      ],
                    ),
                    if (recent.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Text(
                          'أول ما تبعت لرقم هيظهر هنا.',
                          style: body(14, color: muted),
                        ),
                      ),
                    for (final x in recent.take(3))
                      ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 44),
                        child: Row(
                          children: [
                            Expanded(
                              child: Align(
                                alignment: AlignmentDirectional.centerStart,
                                child: Phone(
                                  x.phone,
                                  style: body(16, weight: 500),
                                ),
                              ),
                            ),
                            StatusPill(x.status),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
          );
        },
      );

  Widget _panel(List<Widget> children) => Container(
    padding: const EdgeInsets.fromLTRB(18, 26, 18, 18),
    decoration: BoxDecoration(color: forest, borderRadius: arch(100, 32)),
    child: Column(
      children: [
        Container(
          width: 84,
          height: 84,
          alignment: Alignment.center,
          decoration: const BoxDecoration(
            color: forestLight,
            shape: BoxShape.circle,
          ),
          child: ic('chat', size: 42, color: live, w: 1.9),
        ),
        const SizedBox(height: 12),
        ...children,
      ],
    ),
  );

  Widget _allDone() => _panel([
    Text('خلصت كل الأرقام', style: head(26, color: Colors.white, weight: 800)),
    const SizedBox(height: 4),
    Text(
      'راجع اللي لسه ما وصلوش، أو أنهي الحملة.',
      textAlign: TextAlign.center,
      style: body(15, color: paleGreen),
    ),
    const SizedBox(height: 6),
  ]);

  Widget _current(Campaign c, Recipient r) => _panel([
    Text(
      r.savedAs ?? countryName(r.iso),
      style: r.savedAs == null
          ? body(14, color: paleGreen)
          : body(16, color: amber, weight: 600),
    ),
    FittedBox(
      child: Phone(r.phone, style: head(29, color: Colors.white, weight: 800)),
    ),
    const SizedBox(height: 12),
    if (r.status != SendStatus.opened) ...[
      BigButton(
        'افتح المحادثة في واتساب',
        () => _open(c, r),
        color: live,
        height: 62,
        size: 20,
      ),
      const SizedBox(height: 12),
      Text(
        c.body.isEmpty
            ? 'المحادثة هتفتح، وبعدها ابعت الصورة من هنا.'
            : 'الرسالة هتبقى مكتوبة، وإنت تدوس إرسال.',
        textAlign: TextAlign.center,
        style: body(14, color: paleGreen),
      ),
    ] else ...[
      if (c.image != null) ...[
        BigButton(
          'ابعت الصورة في نفس المحادثة',
          () => _shareImage(c),
          icon: 'img',
          color: forestLight,
          textColor: Colors.white,
          height: 52,
          size: 16,
        ),
        const SizedBox(height: 6),
        Text(
          'اختار نفس الرقم من المحادثات الأخيرة.',
          style: body(13, color: paleGreen),
        ),
        const SizedBox(height: 10),
      ],
      Text('إيه اللي ظهر عندك؟', style: head(20, color: Colors.white)),
      const SizedBox(height: 10),
      Row(
        children: [
          Expanded(
            child: BigButton(
              'وصلت',
              () => _mark(r, SendStatus.delivered),
              icon: 'dbl',
              color: live,
              size: 18,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: BigButton(
              'اتبعتت',
              () => _mark(r, SendStatus.sent),
              icon: 'check',
              color: Colors.white,
              size: 18,
            ),
          ),
        ],
      ),
      const SizedBox(height: 10),
      Row(
        children: [
          Expanded(
            child: BigButton(
              'فشلت',
              () => _mark(r, SendStatus.failed),
              icon: 'x',
              color: rose,
              textColor: roseInk,
              size: 18,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: BigButton(
              'بعدين',
              () => _mark(r, SendStatus.pending),
              icon: 'clock',
              color: forestLight,
              textColor: Colors.white,
              size: 18,
            ),
          ),
        ],
      ),
      TextButton(
        onPressed: () => _open(c, r),
        child: Text(
          'افتح المحادثة تاني',
          style: body(14, color: paleGreen, weight: 600),
        ),
      ),
    ],
  ]);
}

/// Everyone in a campaign, by status. A status can be corrected here, also
/// after the campaign is over.
class RecipientsPage extends StatefulWidget {
  const RecipientsPage(this.campaignId, {super.key, this.filter});
  final int campaignId;
  final SendStatus? filter;

  @override
  State<RecipientsPage> createState() => _RecipientsPageState();
}

class _RecipientsPageState extends State<RecipientsPage> {
  late SendStatus? _filter = widget.filter;

  Future<void> _menu(Recipient r) async {
    const choices = [SendStatus.delivered, SendStatus.sent, SendStatus.failed];
    final pick = await pickFrom(context, isolatedPhone(r.phone), [
      ('chat', 'افتح المحادثة وشوف العلامات'),
      ('dbl', 'وصلت'),
      ('check', 'اتبعتت'),
      ('x', 'فشلت'),
      r.blocked
          ? ('check', 'رجّعه للحملات')
          : ('block', 'لا تراسلني: استبعده من كل الحملات'),
    ]);
    if (pick == null || !mounted) return;
    if (pick == 0) {
      await withWhatsApp(context, (app) => sender.openChat(app, r.phone, ''));
    } else if (pick == 4) {
      await repo.setBlocked(r.phone, !r.blocked);
    } else {
      await repo.setStatus(r.id, choices[pick - 1]);
    }
  }

  @override
  Widget build(BuildContext context) => Live<List<Recipient>>(
    load: () => repo.recipients(widget.campaignId),
    builder: (context, all) {
      final shown = all
          .where((r) => _filter == null || r.status == _filter)
          .toList();
      return AppPage(
        title: 'أرقام الحملة',
        subtitle: 'دوس على أي رقم عشان تغيّر حالته',
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              Choice(
                'الكل ${all.length}',
                _filter == null,
                () => setState(() => _filter = null),
              ),
              for (final s in SendStatus.values)
                if (all.any((r) => r.status == s) || _filter == s)
                  Choice(
                    '${s.label} ${all.where((r) => r.status == s).length}',
                    _filter == s,
                    () => setState(() => _filter = s),
                  ),
            ],
          ),
          const SizedBox(height: 14),
          for (final r in shown) ...[
            Tile(
              onTap: () => _menu(r),
              radius: BorderRadius.circular(18),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Phone(r.phone),
                        Text(
                          r.savedAs ?? countryName(r.iso),
                          style: body(13, color: muted),
                        ),
                      ],
                    ),
                  ),
                  if (r.blocked && r.waiting)
                    const Pill('لا تراسلني', color: rose, textColor: roseInk)
                  else
                    StatusPill(r.status),
                ],
              ),
            ),
            const SizedBox(height: 8),
          ],
        ],
      );
    },
  );
}

class DonePage extends StatelessWidget {
  const DonePage(this.campaignId, {super.key, this.celebrate = false});
  final int campaignId;
  final bool celebrate;

  @override
  Widget build(BuildContext context) => Live<CampaignSummary?>(
    load: () => repo.summary(campaignId),
    builder: (context, s) {
      if (s == null) return const Scaffold();
      final c = s.campaign;
      return DarkTop(
        child: Scaffold(
          body: Confetti(
            on: celebrate,
            child: Column(
              children: [
                Expanded(
                  child: ListView(
                    padding: EdgeInsets.zero,
                    children: [
                      Container(
                        height: 340 + MediaQuery.paddingOf(context).top,
                        padding: EdgeInsets.only(
                          top: MediaQuery.paddingOf(context).top + 30,
                        ),
                        clipBehavior: Clip.antiAlias,
                        decoration: const BoxDecoration(
                          color: forest,
                          borderRadius: BorderRadius.vertical(
                            bottom: Radius.circular(195),
                          ),
                        ),
                        child: Column(
                          children: [
                            Text.rich(
                              TextSpan(
                                text: 'الحملة ',
                                children: [
                                  TextSpan(
                                    text: 'تمت',
                                    style: head(38, color: amber, weight: 800),
                                  ),
                                ],
                              ),
                              style: head(
                                38,
                                color: Colors.white,
                                weight: 800,
                                height: 1.25,
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 40,
                              ),
                              child: Text(
                                'جروب ${s.groupName}، ${shortDate(c.finishedAt ?? c.createdAt)}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: body(16, color: paleGreen),
                              ),
                            ),
                            const Spacer(),
                            Image.asset(
                              'assets/images/robot.png',
                              width: 200,
                              height: 207,
                              excludeFromSemantics: true,
                            ),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
                        child: Column(
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Stat(
                                    s.delivered,
                                    'وصلت',
                                    color: green,
                                    textColor: Colors.white,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(child: Stat(s.sent, 'اتبعتت')),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Stat(
                                    s.failed,
                                    'فشلت',
                                    color: rose,
                                    textColor: roseInk,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            Text(
                              '${s.left > 0 ? '${numbers(s.left)} ما اتبعتلهمش. ' : ''}'
                              'الأرقام دي حسب اللي إنت علّمته بنفسك أثناء الإرسال.',
                              textAlign: TextAlign.center,
                              style: body(14, color: muted),
                            ),
                            const SizedBox(height: 14),
                            Tile(
                              onTap: () => go(
                                context,
                                RecipientsPage(
                                  campaignId,
                                  filter: s.sent > 0 ? SendStatus.sent : null,
                                ),
                              ),
                              radius: BorderRadius.circular(20),
                              padding: const EdgeInsets.all(18),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      s.sent > 0
                                          ? 'راجع اللي اتبعتت ولسه ما وصلتش (${s.sent})'
                                          : 'شوف كل الأرقام',
                                      style: body(15, weight: 600),
                                    ),
                                  ),
                                  ic('go', size: 22, color: green, w: 2.4),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: EdgeInsets.fromLTRB(
                    20,
                    14,
                    20,
                    8 + MediaQuery.paddingOf(context).bottom,
                  ),
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(28),
                    ),
                  ),
                  child: Column(
                    children: [
                      BigButton('ابدأ حملة جديدة', () async {
                        final g = await repo.group(c.groupId);
                        if (!context.mounted) return;
                        replaceWith(
                          context,
                          g?.activeCampaign != null
                              ? SendPage(g!.activeCampaign!)
                              : ComposePage(c.groupId),
                        );
                      }, icon: 'flag'),
                      TextButton(
                        onPressed: () =>
                            Navigator.of(context).popUntil((r) => r.isFirst),
                        child: Text(
                          'ارجع للرئيسية',
                          style: body(16, weight: 600),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}
