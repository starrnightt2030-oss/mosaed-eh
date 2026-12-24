import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../data/models.dart';
import 'format.dart';
import 'groups.dart';
import 'send.dart';
import 'theme.dart';

class CampaignsPage extends StatelessWidget {
  const CampaignsPage({super.key});

  @override
  Widget build(BuildContext context) => Live<List<CampaignSummary>>(
    load: repo.summaries,
    builder: (context, all) {
      final running = all.where((s) => !s.campaign.done).length;
      return AppPage(
        title: 'الحملات',
        subtitle: all.isEmpty
            ? null
            : '$running شغالة، ${all.length - running} خلصت',
        action: ArchButton(
          'plus',
          'حملة جديدة: اختار جروب',
          () => go(context, const GroupsPage()),
          color: amber,
        ),
        children: [
          if (all.isEmpty)
            const Empty('مفيش حملات لسه', 'افتح جروب ودوس "ابدأ حملة جديدة".'),
          for (final s in all) ...[
            _card(context, s),
            const SizedBox(height: 11),
          ],
        ],
      );
    },
  );

  Widget _card(BuildContext context, CampaignSummary s) {
    final done = s.campaign.done;
    return Tile(
      onTap: () =>
          go(context, done ? DonePage(s.campaign.id) : SendPage(s.campaign.id)),
      padding: const EdgeInsets.fromLTRB(16, 15, 16, 15),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  s.groupName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: head(19),
                ),
              ),
              const SizedBox(width: 8),
              done
                  ? const Pill('تمت', icon: 'check')
                  : const Pill('شغالة', color: honey, textColor: honeyInk),
            ],
          ),
          const SizedBox(height: 8),
          Bar(s.progress, color: done ? green : const Color(0xFFB27B00)),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Text(
                  done
                      ? 'وصلت لـ ${s.delivered} من ${s.total}'
                      : '${s.handled} من ${s.total} رقم',
                  style: body(14, color: muted),
                ),
              ),
              Text(
                shortDate(s.campaign.finishedAt ?? s.campaign.createdAt),
                style: body(14, color: muted),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
