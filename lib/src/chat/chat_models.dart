/// Live Chat data types (wire-compatible with `/partner/livechat/v1`).
library;

/// A signed-in user of YOUR app. [userHash] = HMAC-SHA256(identity secret,
/// userId), computed on your server — never ship the secret in the app.
class ChatIdentity {
  const ChatIdentity({required this.userId, required this.userHash, this.name, this.email, this.phone, this.avatarUrl});
  final String userId;
  final String userHash;
  final String? name;
  final String? email;
  final String? phone;
  final String? avatarUrl;

  Map<String, dynamic> toJson() => {
        'userId': userId,
        'userHash': userHash,
        if (name != null) 'name': name,
        if (email != null) 'email': email,
        if (phone != null) 'phone': phone,
        if (avatarUrl != null) 'avatarUrl': avatarUrl,
      };
}

enum ChatConnection { idle, connecting, connected, reconnecting }

enum TeamStatus { online, away, offline }

TeamStatus? _status(Object? v) => switch (v) { 'online' => TeamStatus.online, 'away' => TeamStatus.away, 'offline' => TeamStatus.offline, _ => null };

class ChatUser {
  ChatUser.fromJson(Map<String, dynamic> j)
      : id = j['id'] as String,
        externalId = j['externalId'] as String?,
        name = j['name'] as String?,
        email = j['email'] as String?,
        phone = j['phone'] as String?,
        avatarUrl = j['avatarUrl'] as String?,
        attributes = Map<String, dynamic>.from((j['attributes'] as Map?) ?? const {}),
        tags = List<String>.from((j['tags'] as List?) ?? const []);
  final String id;
  final String? externalId;
  final String? name;
  final String? email;
  final String? phone;
  final String? avatarUrl;
  final Map<String, dynamic> attributes;
  final List<String> tags;
}

class ChatMember {
  ChatMember.fromJson(Map<String, dynamic> j)
      : id = j['id'] as String,
        externalId = j['externalId'] as String?,
        name = j['name'] as String?,
        avatarUrl = j['avatarUrl'] as String?;
  final String id;
  final String? externalId;
  final String? name;
  final String? avatarUrl;
}

/// A conversation: `support` (with the team), `direct` (two users) or `group`.
class ChatThread {
  ChatThread.fromJson(Map<String, dynamic> j)
      : id = j['id'] as String,
        kind = j['kind'] as String,
        subject = j['subject'] as String?,
        externalRef = j['externalRef'] as String?,
        status = (j['status'] as String?) ?? 'open',
        seq = (j['seq'] as num?)?.toInt() ?? 0,
        lastMessageAt = j['lastMessageAt'] == null ? null : DateTime.parse(j['lastMessageAt'] as String),
        unread = (j['unread'] as num?)?.toInt() ?? 0,
        lastReadSeq = (j['lastReadSeq'] as num?)?.toInt() ?? 0,
        reads = ((j['reads'] as Map?) ?? const {}).map((k, v) => MapEntry(k as String, (v as num).toInt())),
        members = ((j['members'] as List?) ?? const []).map((m) => ChatMember.fromJson(Map<String, dynamic>.from(m as Map))).toList(),
        rating = (j['rating'] as num?)?.toInt(),
        metadata = j['metadata'] == null ? null : Map<String, dynamic>.from(j['metadata'] as Map);

  ChatThread._copy(ChatThread t, {int? unread, int? lastReadSeq, int? seq, DateTime? lastMessageAt, String? status, Map<String, int>? reads})
      : id = t.id,
        kind = t.kind,
        subject = t.subject,
        externalRef = t.externalRef,
        status = status ?? t.status,
        seq = seq ?? t.seq,
        lastMessageAt = lastMessageAt ?? t.lastMessageAt,
        unread = unread ?? t.unread,
        lastReadSeq = lastReadSeq ?? t.lastReadSeq,
        reads = reads ?? t.reads,
        members = t.members,
        rating = t.rating,
        metadata = t.metadata;

  ChatThread copyWith({int? unread, int? lastReadSeq, int? seq, DateTime? lastMessageAt, String? status, Map<String, int>? reads}) =>
      ChatThread._copy(this, unread: unread, lastReadSeq: lastReadSeq, seq: seq, lastMessageAt: lastMessageAt, status: status, reads: reads);

  final String id;
  final String kind;
  final String? subject;
  final String? externalRef;
  final String status;
  final int seq;
  final DateTime? lastMessageAt;
  final int unread;
  final int lastReadSeq;

  /// Support: `{'team': seq}` (what the team has seen). Direct/group: per member id.
  final Map<String, int> reads;
  final List<ChatMember> members;
  final int? rating;
  final Map<String, dynamic>? metadata;
}

class ChatFile {
  ChatFile.fromJson(Map<String, dynamic> j)
      : id = j['id'] as String,
        name = j['name'] as String,
        mime = j['mime'] as String,
        size = (j['size'] as num).toInt(),
        kind = j['kind'] as String,
        url = j['url'] as String?,
        expiresAt = j['expiresAt'] == null ? null : DateTime.tryParse(j['expiresAt'] as String);
  final String id;
  final String name;
  final String mime;
  final int size;
  final String kind;

  /// Relative to the API base, signed and short-lived — see [NexusChat.refreshFile].
  final String? url;

  /// When [url] stops working (about an hour after it was issued).
  final DateTime? expiresAt;

  /// A voice message or other audio — the chat screen plays it in place.
  bool get isAudio => kind == 'audio' || mime.startsWith('audio/');
}

/// One entry of a conversation's log.
class ChatEvent {
  ChatEvent.fromJson(Map<String, dynamic> j)
      : id = j['id'] as String,
        threadId = j['threadId'] as String,
        seq = (j['seq'] as num).toInt(),
        type = j['type'] as String,
        authorKind = (j['author'] as Map)['kind'] as String,
        authorId = (j['author'] as Map)['id'] as String?,
        authorName = (j['author'] as Map)['name'] as String?,
        text = j['text'] as String?,
        data = j['data'] == null ? null : Map<String, dynamic>.from(j['data'] as Map),
        clientId = j['clientId'] as String?,
        createdAt = DateTime.parse(j['createdAt'] as String),
        editedAt = j['editedAt'] == null ? null : DateTime.parse(j['editedAt'] as String),
        deletedAt = j['deletedAt'] == null ? null : DateTime.parse(j['deletedAt'] as String);

  ChatEvent.revised(ChatEvent e, {required this.text, this.editedAt, this.deletedAt, Map<String, dynamic>? data, bool clearData = false})
      : id = e.id,
        threadId = e.threadId,
        seq = e.seq,
        type = e.type,
        authorKind = e.authorKind,
        authorId = e.authorId,
        authorName = e.authorName,
        data = clearData ? null : (data ?? e.data),
        clientId = e.clientId,
        createdAt = e.createdAt;

  final String id;
  final String threadId;
  final int seq;

  /// message | edit | delete | system | rating
  final String type;

  /// user (an end user — [authorId] set) | agent | bot | system (display name only).
  final String authorKind;
  final String? authorId;
  final String? authorName;
  final String? text;
  final Map<String, dynamic>? data;
  final String? clientId;
  final DateTime createdAt;
  final DateTime? editedAt;
  final DateTime? deletedAt;

  List<ChatFile> get files => ((data?['files'] as List?) ?? const []).map((f) => ChatFile.fromJson(Map<String, dynamic>.from(f as Map))).toList();
}

/// A message on its way to the server (persisted; retried until confirmed).
class PendingMessage {
  PendingMessage({required this.clientId, required this.threadId, this.text, this.fileIds = const [], this.replyTo, required this.createdAt, this.failed = false, this.error});

  factory PendingMessage.fromJson(Map<String, dynamic> j) => PendingMessage(
        clientId: j['clientId'] as String,
        threadId: j['threadId'] as String,
        text: j['text'] as String?,
        fileIds: List<String>.from((j['fileIds'] as List?) ?? const []),
        replyTo: j['replyTo'] as String?,
        createdAt: DateTime.parse(j['createdAt'] as String),
      );

  final String clientId;
  final String threadId;
  final String? text;
  final List<String> fileIds;
  final String? replyTo;
  final DateTime createdAt;
  bool failed;
  String? error;

  Map<String, dynamic> toJson() => {'clientId': clientId, 'threadId': threadId, 'text': text, 'fileIds': fileIds, 'replyTo': replyTo, 'createdAt': createdAt.toIso8601String()};
}

class ChatException implements Exception {
  ChatException(this.message, this.status, {this.code, this.retryAfter});
  final String message;
  final int status;
  final String? code;
  final int? retryAfter;

  /// Network trouble, a server hiccup or a rate limit: trying again later can work.
  bool get retryable => status == 0 || status == 429 || status >= 500;

  @override
  String toString() => 'ChatException($status${code != null ? ' $code' : ''}): $message';
}

TeamStatus? parseTeamStatus(Object? v) => _status(v);
