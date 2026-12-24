class Group {
  Group.fromRow(Map<String, Object?> r)
    : id = r['id'] as int,
      name = r['name'] as String,
      contacts = (r['contacts'] as int?) ?? 0,
      activeCampaign = r['active_id'] as int?,
      doneCampaigns = (r['done_count'] as int?) ?? 0,
      activeLeft = (r['active_left'] as int?) ?? 0,
      lastDone = r['last_done'] == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(r['last_done'] as int);
  final int id;
  final String name;
  final int contacts;
  final int? activeCampaign;
  final int doneCampaigns;
  final int activeLeft;
  final DateTime? lastDone;
}

class Contact {
  Contact.fromRow(Map<String, Object?> r)
    : id = r['id'] as int,
      phone = r['phone'] as String,
      iso = r['iso'] as String?,
      blocked = (r['blocked'] as int? ?? 0) == 1,
      savedAs = r['saved_as'] as String?,
      inPhone = r['in_phone'] == 1;
  final int id;
  final String phone;
  final String? iso;
  final bool blocked;

  /// The name this app gave it in the phone's contacts.
  final String? savedAs;

  /// Also true for one that the user had saved before.
  final bool inPhone;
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

/// A campaign with its group's name and its counts.
class CampaignSummary {
  CampaignSummary.fromRow(Map<String, Object?> r)
    : campaign = Campaign.fromRow(r),
      groupName = r['group_name'] as String,
      total = r['total'] as int,
      sent = r['sent'] as int,
      delivered = r['delivered'] as int,
      failed = r['failed'] as int;
  final Campaign campaign;
  final String groupName;
  final int total;
  final int sent;
  final int delivered;
  final int failed;
  int get handled => sent + delivered + failed;
  int get left => total - handled;
  double get progress => total == 0 ? 0 : handled / total;
}

/// The app opens the chat; the user presses send and says what happened.
/// No status here comes from WhatsApp itself.
enum SendStatus {
  pending('لسه'),
  opened('المحادثة اتفتحت'),
  sent('اتبعتت'),
  delivered('وصلت'),
  failed('فشلت');

  const SendStatus(this.label);
  final String label;
}

class Recipient {
  Recipient.fromRow(Map<String, Object?> r)
    : id = r['id'] as int,
      phone = r['phone'] as String,
      iso = r['iso'] as String?,
      status = SendStatus.values.byName(r['status'] as String),
      updatedAt = r['updated_at'] as int?,
      savedAs = r['saved_as'] as String?,
      blocked = (r['blocked'] as int? ?? 0) == 1;
  final int id;
  final String phone;
  final String? iso;
  final SendStatus status;
  final int? updatedAt;
  final String? savedAs;
  bool get waiting =>
      status == SendStatus.pending || status == SendStatus.opened;
  final bool blocked;
}
