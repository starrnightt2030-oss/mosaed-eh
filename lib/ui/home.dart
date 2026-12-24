import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../data/models.dart';
import 'campaigns.dart';
import 'extract.dart';
import 'format.dart';
import 'groups.dart';
import 'send.dart';
import 'settings.dart';
import 'texts.dart';
import 'theme.dart';

class SplashPage extends StatelessWidget {
  const SplashPage({super.key});

  @override
  Widget build(BuildContext context) => DarkTop(
    child: Scaffold(
      backgroundColor: forest,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
          child: Column(
            children: [
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    child: Column(
                      children: [
                        Image.asset(
                          'assets/images/logo.png',
                          width: 236,
                          height: 236,
                          semanticLabel: 'لوجو مساعد ايه',
                        ),
                        const SizedBox(height: 26),
                        Text.rich(
                          TextSpan(
                            text: 'من الصورة للرسالة\n',
                            children: [
                              TextSpan(
                                text: 'بكل سهولة',
                                style: head(34, color: amber, weight: 800),
                              ),
                            ],
                          ),
                          textAlign: TextAlign.center,
                          style: head(34, color: Colors.white, weight: 800),
                        ),
                        const SizedBox(height: 18),
                        Text(
                          'طلّع الأرقام، رتّبها في جروبات،\nوتابع كل رسالة لحد ما توصل.',
                          textAlign: TextAlign.center,
                          style: body(16, color: paleGreen),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              BigButton('يلا نبدأ', () async {
                await repo.setSetting('started', '1');
                if (context.mounted) replaceWith(context, const HomePage());
              }),
              const SizedBox(height: 12),
              Text(
                'أرقامك بتتحفظ على موبايلك بس',
                style: body(13, color: paleGreen),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

typedef _HomeData = ({List<CampaignSummary> campaigns, int groups, int texts});

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  Future<_HomeData> _load() async => (
    campaigns: await repo.summaries(),
    groups: (await repo.groups()).length,
    texts: (await repo.templates()).length,
  );

  @override
  Widget build(BuildContext context) => Live<_HomeData>(
    load: _load,
    builder: (context, d) {
      final running = d.campaigns.where((c) => !c.campaign.done).toList();
      final done = d.campaigns.length - running.length;
      return DarkTop(
        child: Scaffold(
          body: ListView(
            padding: EdgeInsets.zero,
            children: [
              _header(context),
              Padding(
                padding: EdgeInsets.fromLTRB(
                  20,
                  18,
                  20,
                  20 + MediaQuery.paddingOf(context).bottom,
                ),
                child: Column(
                  children: [
                    if (running.isNotEmpty) ...[
                      _RunningCard(running.first),
                      const SizedBox(height: 16),
                    ],
                    const _ExtractGate(),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        _gate(
                          context,
                          'الجروبات',
                          count(
                            d.groups,
                            'جروب واحد',
                            'جروبين',
                            'جروبات',
                            'جروب',
                          ),
                          'people',
                          green,
                          Colors.white,
                          const Color(0xFF0B9447),
                          const GroupsPage(),
                        ),
                        const SizedBox(width: 11),
                        _gate(
                          context,
                          'النصوص',
                          count(d.texts, 'نص واحد', 'نصين', 'نصوص', 'نص'),
                          'text',
                          Colors.white,
                          ink,
                          mint,
                          const TextsPage(),
                        ),
                        const SizedBox(width: 11),
                        _gate(
                          context,
                          'الحملات',
                          done == 0 ? 'لسه مفيش' : '$done خلصت',
                          'flag',
                          navy,
                          Colors.white,
                          const Color(0xFF23407F),
                          const CampaignsPage(),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    },
  );

  Widget _header(BuildContext context) => Container(
    clipBehavior: Clip.antiAlias,
    decoration: const BoxDecoration(
      color: forest,
      borderRadius: BorderRadius.vertical(bottom: Radius.circular(44)),
    ),
    padding: EdgeInsets.only(top: MediaQuery.paddingOf(context).top + 14),
    child: Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(
            children: [
              Expanded(
                child: Text.rich(
                  TextSpan(
                    text: 'مساعد ',
                    children: [
                      TextSpan(
                        text: 'ايه',
                        style: head(27, color: amber, weight: 800),
                      ),
                    ],
                  ),
                  style: head(27, color: Colors.white, weight: 800),
                ),
              ),
              ArchButton(
                'gear',
                'الإعدادات',
                () => go(context, const SettingsPage()),
                color: forestLight,
                iconColor: Colors.white,
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsetsDirectional.only(start: 20, end: 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 34),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'هنبعت لمين النهارده؟',
                        style: head(
                          29,
                          color: Colors.white,
                          weight: 800,
                          height: 1.25,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'ابدأ بصورة، والباقي عليّا.',
                        style: body(14, color: paleGreen),
                      ),
                    ],
                  ),
                ),
              ),
              Image.asset(
                'assets/images/robot.png',
                width: 158,
                height: 164,
                excludeFromSemantics: true,
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _gate(
    BuildContext context,
    String title,
    String sub,
    String icon,
    Color color,
    Color fg,
    Color circle,
    Widget page,
  ) => Expanded(
    child: Tile(
      onTap: () => go(context, page),
      color: color,
      radius: arch(56, 22),
      padding: const EdgeInsets.fromLTRB(6, 14, 6, 14),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 200),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Container(
              width: 80,
              height: 80,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: circle, shape: BoxShape.circle),
              child: ic(icon, size: 38, color: fg, w: 1.9),
            ),
            Column(
              children: [
                FittedBox(
                  child: Text(title, style: head(20, color: fg)),
                ),
                Text(
                  sub,
                  textAlign: TextAlign.center,
                  style: body(13, color: fg),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

class _RunningCard extends StatelessWidget {
  const _RunningCard(this.s);
  final CampaignSummary s;

  @override
  Widget build(BuildContext context) => Tile(
    onTap: () => go(context, SendPage(s.campaign.id)),
    padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
    child: Column(
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'حملة ${s.groupName}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: head(18),
              ),
            ),
            const SizedBox(width: 8),
            const Pill('شغالة دلوقتي', color: honey, textColor: honeyInk),
          ],
        ),
        const SizedBox(height: 9),
        Bar(s.progress),
        const SizedBox(height: 9),
        Row(
          children: [
            Expanded(
              child: Text(
                'خلصت ${s.handled} من ${s.total} رقم',
                style: body(14, color: muted),
              ),
            ),
            Text('كمّل الإرسال', style: body(14, color: green, weight: 600)),
            ic('go', size: 18, color: green, w: 2.4),
          ],
        ),
      ],
    ),
  );
}

class _ExtractGate extends StatelessWidget {
  const _ExtractGate();

  @override
  Widget build(BuildContext context) => Tile(
    onTap: () => go(context, const ExtractPage()),
    color: amber,
    // In a right-to-left page the picture side is the end side.
    radius: const BorderRadius.horizontal(
      left: Radius.circular(79),
      right: Radius.circular(30),
    ),
    padding: const EdgeInsets.all(22),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'استخرج أرقام\nمن صورة',
                style: head(25, weight: 800, height: 1.2),
              ),
              const SizedBox(height: 4),
              Text('صورة أو أكتر في المرة', style: body(14)),
            ],
          ),
        ),
        const SizedBox(width: 10),
        ExcludeSemantics(
          child: Container(
            width: 114,
            height: 114,
            decoration: const BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (final (i, c) in const [
                      live,
                      amber,
                      Color(0xFF7FA8FF),
                    ].indexed) ...[
                      if (i > 0) const SizedBox(height: 11),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            width: 44,
                            height: 7,
                            decoration: BoxDecoration(
                              color: ink,
                              borderRadius: BorderRadius.circular(7),
                            ),
                          ),
                          const SizedBox(width: 7),
                          Container(
                            width: 14,
                            height: 14,
                            decoration: BoxDecoration(
                              color: c,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
                Container(
                  width: 90,
                  height: 4,
                  decoration: BoxDecoration(
                    color: green,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}
