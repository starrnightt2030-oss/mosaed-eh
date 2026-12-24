class Group {
  Group.fromRow(Map<String, Object?> r)
      : id = r['id'] as int,
        name = r['name'] as String,
        contacts = (r['contacts'] as int?) ?? 0,
        activeCampaign = r['active_id'] as int?,
        doneCampaigns = (r['done_count'] as int?) ?? 0;
  final int id;
  final String name;
  final int contacts;
  final int? activeCampaign;
  final int doneCampaigns;
}

class Contact {
  Contact.fromRow(Map<String, Object?> r)
      : id = r['id'] as int,
        phone = r['phone'] as String,
        iso = r['iso'] as String?,
        blocked = (r['blocked'] as int? ?? 0) == 1;
  final int id;
  final String phone;
  final String? iso;
  final bool blocked;
}

class Template {
  Template.fromRow(Map<String, Object?> r)
      : id = r['id'] as int,
        title = r['title'] as String,
        body = r['body'] as String,
        image = r['image'] as String?;
  final int id;
  final String title;
  final String body;
  final String? image;
}

class Campaign {
  Campaign.fromRow(Map<String, Object?> r)
      : id = r['id'] as int,
        groupId = r['group_id'] as int,
        body = r['body'] as String,
        image = r['image'] as String?,
        createdAt = DateTime.fromMillisecondsSinceEpoch(r['created_at'] as int),
        finishedAt = r['finished_at'] == null
            ? null
            : DateTime.fromMillisecondsSinceEpoch(r['finished_at'] as int);
  final int id;
  final int groupId;
  final String body;
  final String? image;
  final DateTime createdAt;
  final DateTime? finishedAt;
  bool get done => finishedAt != null;
}

/// The app opens the chat; the user presses send and says what happened.
/// No status here comes from WhatsApp itself.
enum SendStatus {
  pending('لم يُرسل'),
  opened('المحادثة اتفتحت'),
  sent('اتبعتت'),
  delivered('وصلت ✓✓'),
  failed('فشل');

  const SendStatus(this.label);
  final String label;
}

class Recipient {
  Recipient.fromRow(Map<String, Object?> r)
      : id = r['id'] as int,
        phone = r['phone'] as String,
        iso = r['iso'] as String?,
        status = SendStatus.values.byName(r['status'] as String),
        blocked = (r['blocked'] as int? ?? 0) == 1;
  final int id;
  final String phone;
  final String? iso;
  final SendStatus status;
  final bool blocked;
}
