/// Live Chat data types (wire-compatible with `/partner/livechat/v1`).
library;

import 'dart:typed_data';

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
  const ChatFile({required this.id, required this.name, required this.mime, required this.size, required this.kind, this.url, this.expiresAt});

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

  /// A picture the chat screen shows in place (JPEG, PNG, GIF or WebP — the
  /// types the server serves for display; other images open like any file).
  bool get isImage => const {'image/jpeg', 'image/png', 'image/gif', 'image/webp'}.contains(mime);

  bool get isVideo => kind == 'video' || mime.startsWith('video/');

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'mime': mime, 'size': size, 'kind': kind};
}

/// A file to send: its bytes (at most [NexusChat.maxFileBytes]) and its name.
/// The server decides the type from the bytes; the name's extension only
/// matters for Office documents (`.docx`, `.xlsx`, `.pptx`) and `.csv`.
class ChatAttachment {
  const ChatAttachment(this.bytes, this.name);
  final Uint8List bytes;
  final String name;
}

/// One person's reaction to a message. Everyone has at most one per message
/// (a new one replaces the old). In a support chat the team reacts as one:
/// [authorKind] `agent`/`bot`, no [authorId], [authorName] = who did it.
class ChatReaction {
  const ChatReaction({required this.emoji, required this.authorKind, this.authorId, this.authorName, this.at});

  ChatReaction.fromJson(Map<String, dynamic> j)
      : emoji = j['emoji'] as String,
        authorKind = ((j['author'] as Map?)?['kind'] as String?) ?? 'user',
        authorId = (j['author'] as Map?)?['id'] as String?,
        authorName = (j['author'] as Map?)?['name'] as String?,
        at = j['at'] == null ? null : DateTime.tryParse(j['at'] as String);

  final String emoji;

  /// user (an end user — [authorId] set) | agent | bot.
  final String authorKind;
  final String? authorId;
  final String? authorName;
  final DateTime? at;

  /// Whose reaction this is — one per key: a user's id, or `team`.
  String get key => authorKind == 'user' && authorId != null ? authorId! : 'team';

  bool isBy(String? userId) => authorKind == 'user' && authorId != null && authorId == userId;

  Map<String, dynamic> toJson() => {
        'emoji': emoji,
        'author': {'kind': authorKind, 'id': authorId, 'name': authorName},
        if (at != null) 'at': at!.toUtc().toIso8601String(),
      };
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

  /// Everyone's reactions to this message, oldest first.
  List<ChatReaction> get reactions => [
        for (final r in (data?['reactions'] is List ? data!['reactions'] as List : const []))
          if (r is Map && r['emoji'] is String) ChatReaction.fromJson(Map<String, dynamic>.from(r)),
      ];

  /// The message this one replies to (its event id), if any.
  String? get replyTo => data?['replyTo'] as String?;

  /// Where [replyTo] sits in the conversation (see `NexusChat.quoted`).
  int? get replyToSeq => (data?['replyToSeq'] as num?)?.toInt();

  /// The reaction of user [userId] (usually `chat.user?.id`), if any.
  String? reactionOf(String? userId) => reactions.where((r) => r.isBy(userId)).firstOrNull?.emoji;
}

/// A message on its way to the server (persisted; retried until confirmed).
class PendingMessage {
  PendingMessage({required this.clientId, required this.threadId, this.text, this.fileIds = const [], this.files = const [], this.replyTo, required this.createdAt, this.failed = false, this.error});

  factory PendingMessage.fromJson(Map<String, dynamic> j) => PendingMessage(
        clientId: j['clientId'] as String,
        threadId: j['threadId'] as String,
        text: j['text'] as String?,
        fileIds: List<String>.from((j['fileIds'] as List?) ?? const []),
        files: [for (final f in (j['files'] as List?) ?? const []) ChatFile.fromJson(Map<String, dynamic>.from(f as Map))],
        replyTo: j['replyTo'] as String?,
        createdAt: DateTime.parse(j['createdAt'] as String),
      );

  final String clientId;
  final String threadId;
  final String? text;
  final List<String> fileIds;

  /// What the uploaded files are (name, type, size) — for showing the message
  /// while it is on its way. Empty for messages queued with bare [fileIds].
  final List<ChatFile> files;
  final String? replyTo;
  final DateTime createdAt;
  bool failed;
  String? error;

  Map<String, dynamic> toJson() => {'clientId': clientId, 'threadId': threadId, 'text': text, 'fileIds': fileIds, if (files.isNotEmpty) 'files': [for (final f in files) f.toJson()], 'replyTo': replyTo, 'createdAt': createdAt.toIso8601String()};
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
