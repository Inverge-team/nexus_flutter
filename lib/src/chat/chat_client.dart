/// Nexus Live Chat for Flutter — support chat with your team, and
/// conversations between users of your apps (e.g. a customer app and a shop
/// app on the same Nexus environment).
///
/// Built to stay correct for as long as the app runs:
///   * every message goes through a persisted OUTBOX with a client id; it is
///     retried with backoff until the server confirms it, and the server
///     dedupes by that id — nothing is lost or sent twice
///   * the socket is only a doorbell: on every (re)connect, app resume and
///     once a minute the client re-syncs from per-conversation sequence
///     numbers and fills any gap
///   * an expired or revoked session is renewed silently
///
/// ```dart
/// final chat = Nexus.instance.chat(identity: ChatIdentity(userId: 'u_42', userHash: hashFromYourServer));
/// chat.messages$.listen((_) => setState(() {}));
/// await chat.start();
/// chat.send('support', text: 'Hi!');
/// ```
library;

import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;

import '../app_identity.dart';
import '../logging.dart';
import '../shield/shield_signing.dart';
import 'chat_models.dart';
import 'chat_notifications.dart';

class _Thread {
  _Thread(this.view, this.countedTo);
  ChatThread view;
  final Map<String, ChatEvent> events = {};
  int lastSeq = 0;
  bool hasOlder = false;

  /// The server's `unread` already counts every event up to this seq.
  int countedTo;
}

class NexusChat {
  NexusChat({
    required String baseUrl,
    this.apiKey,
    this.widgetKey,
    this.sessionToken,
    this._identity,
    this.locale,
    http.Client? client,
    String? storageKey,
  })  : baseUrl = baseUrl.replaceAll(RegExp(r'/+$'), ''),
        _http = client ?? http.Client(),
        _storageKey = storageKey ?? 'nexus.chat.${widgetKey ?? 'app'}' {
    assert(apiKey != null || widgetKey != null || sessionToken != null, 'NexusChat needs apiKey, widgetKey or sessionToken');
  }

  final String baseUrl;
  final String? apiKey;

  /// Talk to the team through this widget (support chat). Optional for user↔user only apps.
  final String? widgetKey;

  /// A session your server minted (`POST /partner/livechat/server/sessions`).
  final Future<String> Function()? sessionToken;
  final String? locale;
  ChatIdentity? _identity;
  final http.Client _http;
  final String _storageKey;

  String? _token;
  DateTime? _expiresAt;
  ChatUser? _user;
  TeamStatus? _status;
  io.Socket? _socket;
  final Map<String, _Thread> _threads = {};
  List<PendingMessage> _outbox = [];
  bool _flushing = false;
  Timer? _flushTimer;
  Timer? _resync;
  StreamSubscription<ChatPushTarget>? _pushSub;
  String? _linkedToken;
  String? _linkedUser;
  String? _viewing;
  Duration _backoff = const Duration(seconds: 1);
  Future<void>? _booting;
  Future<void>? _syncing;
  bool _stopped = true;
  AppLifecycleListener? _lifecycle;
  ChatConnection _connection = ChatConnection.idle;
  final Map<String, DateTime> _lastTyping = {};

  final _changes = StreamController<void>.broadcast();
  final _messages = StreamController<ChatEvent>.broadcast();
  final _typing = StreamController<({String threadId, String? name, bool typing})>.broadcast();
  final _connectionCtl = StreamController<ChatConnection>.broadcast();

  /// Something changed (threads, messages, pending state) — rebuild your UI.
  Stream<void> get changes => _changes.stream;

  /// A new event in a conversation (also fired for your own confirmed messages).
  Stream<ChatEvent> get messages$ => _messages.stream;
  Stream<({String threadId, String? name, bool typing})> get typing$ => _typing.stream;
  Stream<ChatConnection> get connection$ => _connectionCtl.stream;

  ChatUser? get user => _user;
  TeamStatus? get teamStatus => _status;
  ChatConnection get connection => _connection;

  // ── lifecycle ──────────────────────────────────────────────────────────

  /// Sign in (or resume), connect and load conversations. Safe to call again.
  Future<void> start() async {
    _stopped = false;
    await _restore();
    await _boot();
    _connect();
    _resync ??= Timer.periodic(const Duration(minutes: 1), (_) => _wake());
    _lifecycle ??= AppLifecycleListener(onResume: _wake);
    await sync().catchError((Object e) => NexusLog.warn('chat: sync failed: $e'));
    unawaited(_flush());
    // Message notifications on this phone: link its push token to this chat user (and again when it changes).
    unawaited(_linkDevice());
    _pushSub ??= ChatNotifications.pushTargetChanges.listen((_) => unawaited(_linkDevice()));
  }

  /// Link this phone's push token (from Nexus Push) to the signed-in chat user,
  /// so messages reach it while the app is closed. Needs `pushEnabled`.
  Future<void> _linkDevice() async {
    final t = ChatNotifications.pushTarget;
    final me = _user?.id;
    if (t == null || me == null || _stopped) return;
    if (t.token == _linkedToken && me == _linkedUser) return;
    try {
      await _request('POST', '/me/devices', body: {'provider': t.provider, 'platform': t.platform, 'token': t.token});
      _linkedToken = t.token;
      _linkedUser = me;
    } catch (e) {
      NexusLog.warn('chat: could not link this phone for notifications: $e');
    }
  }

  /// The conversation on screen ([threadId]) — no notifications for it, and
  /// its notification is removed. Null when nothing is shown or the app is in
  /// the background. The chat screen does this for you.
  void viewing(String? threadId) {
    _viewing = threadId;
    ChatNotifications.setViewing(threadId);
    _emitViewing();
  }

  void _emitViewing() {
    if (_socket?.connected ?? false) _socket!.emit('view', {'threadId': _viewing});
  }

  /// Disconnect and stop background work. Unsent messages stay stored.
  void stop() {
    if (_viewing != null) viewing(null);
    _stopped = true;
    unawaited(_pushSub?.cancel());
    _pushSub = null;
    _socket?.dispose();
    _socket = null;
    _resync?.cancel();
    _resync = null;
    _flushTimer?.cancel();
    _lifecycle?.dispose();
    _lifecycle = null;
    _setConnection(ChatConnection.idle);
  }

  /// Switch to a verified user (their history loads).
  Future<void> identify(ChatIdentity identity) async {
    _identity = identity;
    await _boot();
    _threads.clear();
    _reconnect();
    await sync();
    unawaited(_linkDevice()); // the phone now notifies this user
  }

  /// Sign out everywhere; a fresh anonymous session starts.
  Future<void> logout() async {
    // This phone stops getting the user's messages.
    final linked = _linkedToken;
    if (linked != null) {
      await _request('POST', '/me/devices/remove', body: {'token': linked}).catchError((_) => null);
      _linkedToken = null;
      _linkedUser = null;
    }
    await _request('POST', '/logout').catchError((_) => null);
    _identity = null;
    _token = null;
    _outbox = [];
    _threads.clear();
    await _persist();
    await _boot();
    _reconnect();
    await sync();
    unawaited(_linkDevice());
  }

  void _wake() {
    if (_stopped) return;
    if (_expiresAt != null && _expiresAt!.difference(DateTime.now()) < const Duration(days: 20) && sessionToken == null) {
      unawaited(_boot().catchError((Object e) => NexusLog.warn('chat: renew failed: $e')));
    }
    unawaited(sync().catchError((_) {}));
    _backoff = const Duration(seconds: 1);
    unawaited(_flush());
    if (_socket != null && _socket!.disconnected) _socket!.connect();
    // The server forgets what's on screen after two minutes: repeat it.
    if (_viewing != null) _emitViewing();
  }

  // ── reading ────────────────────────────────────────────────────────────

  List<ChatThread> get conversations => _threads.values.map((t) => t.view).toList()
    ..sort((a, b) => (b.lastMessageAt ?? DateTime(0)).compareTo(a.lastMessageAt ?? DateTime(0)));

  ChatThread? get supportThread => conversations.where((t) => t.kind == 'support').firstOrNull;

  /// Loaded messages of a conversation, in order.
  List<ChatEvent> messages(String threadId) {
    final t = _threads[threadId];
    if (t == null) return const [];
    return t.events.values.where((e) => e.type == 'message' || e.type == 'system' || e.type == 'rating').toList()..sort((a, b) => a.seq.compareTo(b.seq));
  }

  /// Messages still being sent to this conversation (`support` included).
  List<PendingMessage> pending(String threadId) =>
      _outbox.where((p) => p.threadId == threadId || (p.threadId == 'support' && supportThread?.id == threadId)).toList();

  bool hasOlder(String threadId) => _threads[threadId]?.hasOlder ?? false;

  Future<void> loadOlder(String threadId, {int limit = 50}) async {
    final t = _threads[threadId];
    if (t == null) return;
    final oldest = t.events.values.map((e) => e.seq).fold<int>(t.lastSeq + 1, min);
    final r = await _request('GET', '/threads/${Uri.encodeComponent(threadId)}/events?before=$oldest&limit=$limit') as Map;
    for (final e in (r['events'] as List)) {
      final ev = ChatEvent.fromJson(Map<String, dynamic>.from(e as Map));
      t.events[ev.id] = ev;
    }
    t.hasOlder = r['hasMore'] == true;
    _changes.add(null);
  }

  /// The message [eventId] of a conversation — a loaded one, or one fetched
  /// earlier with [loadQuoted]. Null when not known yet.
  ChatEvent? message(String threadId, String eventId) => _threads[threadId]?.events[eventId] ?? _quoted['$threadId/$eventId'];

  /// The message a reply quotes, when it isn't among the loaded messages:
  /// fetched once by its position ([ChatEvent.replyToSeq]) and kept aside
  /// (it doesn't appear in [messages]). Null if it can't be found.
  Future<ChatEvent?> loadQuoted(String threadId, String eventId, int? seq) {
    final known = message(threadId, eventId);
    if (known != null) return Future.value(known);
    if (seq == null || seq < 1) return Future.value(null);
    return _quoting['$threadId/$eventId'] ??= () async {
      try {
        final r = await _request('GET', '/threads/${Uri.encodeComponent(threadId)}/events?after=${seq - 1}&limit=1') as Map;
        for (final e in (r['events'] as List)) {
          final ev = ChatEvent.fromJson(Map<String, dynamic>.from(e as Map));
          if (ev.id == eventId) {
            _quoted['$threadId/$eventId'] = ev;
            _changes.add(null);
            return ev;
          }
        }
        return null;
      } finally {
        _quoting.remove('$threadId/$eventId');
      }
    }();
  }

  final Map<String, ChatEvent> _quoted = {};
  final Map<String, Future<ChatEvent?>> _quoting = {};

  /// Load older messages until message [seq] is among [messages] (to jump to
  /// a quoted message). False when it can't be reached.
  Future<bool> loadUntil(String threadId, int seq, {int maxPages = 20}) async {
    for (var i = 0; i < maxPages; i++) {
      final t = _threads[threadId];
      if (t == null) return false;
      if (t.events.values.any((e) => e.seq <= seq)) return true;
      if (!t.hasOlder) return false;
      await loadOlder(threadId, limit: 100);
    }
    return false;
  }

  /// Full URL of a file link from a [ChatFile].
  String fileUrl(ChatFile f) => '$baseUrl${f.url ?? ''}';

  /// The file of message [eventId] with a freshly signed link — file links
  /// expire about an hour after they were issued. Null if it is gone.
  Future<ChatFile?> refreshFile(String threadId, String eventId, String fileId) async {
    final t = _threads[threadId];
    final ev = t?.events[eventId];
    if (t == null || ev == null) return null;
    final r = await _request('GET', '/threads/${Uri.encodeComponent(threadId)}/events?after=${ev.seq - 1}&limit=1') as Map;
    for (final e in (r['events'] as List)) {
      final fresh = ChatEvent.fromJson(Map<String, dynamic>.from(e as Map));
      t.events[fresh.id] = fresh;
      if (fresh.id == eventId) return fresh.files.where((f) => f.id == fileId).firstOrNull;
    }
    return null;
  }

  // ── writing ────────────────────────────────────────────────────────────

  /// Queue a message; it is delivered in the background (see [pending]).
  /// [threadId] = a conversation id, or `support` to write to the team.
  PendingMessage send(String threadId, {String? text, List<String> fileIds = const [], String? replyTo}) => _enqueue(threadId, text: text, fileIds: fileIds, replyTo: replyTo);

  PendingMessage _enqueue(String threadId, {String? text, List<String> fileIds = const [], List<ChatFile> files = const [], String? replyTo}) {
    final t = text?.trim();
    if ((t == null || t.isEmpty) && fileIds.isEmpty) throw ArgumentError('text or fileIds is required');
    final p = PendingMessage(clientId: _newId(), threadId: threadId, text: (t?.isEmpty ?? true) ? null : t, fileIds: fileIds, files: files, replyTo: replyTo, createdAt: DateTime.now());
    _outbox.add(p);
    unawaited(_persist());
    _changes.add(null);
    unawaited(_flush());
    return p;
  }

  void retry(String clientId) {
    for (final p in _outbox) {
      if (p.clientId == clientId) {
        p.failed = false;
        p.error = null;
      }
    }
    _backoff = const Duration(seconds: 1);
    _changes.add(null);
    unawaited(_flush());
  }

  void discard(String clientId) {
    _outbox.removeWhere((p) => p.clientId == clientId);
    unawaited(_persist());
    _changes.add(null);
  }

  /// The largest file the server accepts (10 MB).
  static const maxFileBytes = 10 * 1024 * 1024;

  /// The most files one message can carry.
  static const maxFilesPerMessage = 10;

  /// Send a recorded voice message ([bytes] of an `.m4a` / AAC file, or any
  /// audio the API accepts). It is uploaded now — this throws when the upload
  /// fails — then delivered like any message (see [pending]).
  Future<PendingMessage> sendVoice(String threadId, Uint8List bytes, {String fileName = 'voice.m4a', String? replyTo}) =>
      sendFiles(threadId, [ChatAttachment(bytes, fileName)], replyTo: replyTo);

  /// Send one file — an image, video, audio, PDF, text/CSV or Office document
  /// (`.docx`, `.xlsx`, `.pptx`) of at most [maxFileBytes] — with an optional
  /// [caption]. See [sendFiles].
  Future<PendingMessage> sendFile(String threadId, Uint8List bytes, String fileName, {String? caption, String? replyTo}) =>
      sendFiles(threadId, [ChatAttachment(bytes, fileName)], caption: caption, replyTo: replyTo);

  /// Send up to [maxFilesPerMessage] files as ONE message, with an optional
  /// [caption]. The files are uploaded now — this throws a [ChatException]
  /// when one is too large (`file_too_large`), of a type the server refuses,
  /// or can't be uploaded; nothing is sent then. The message itself is then
  /// delivered like any other (see [pending]), offline included.
  Future<PendingMessage> sendFiles(String threadId, List<ChatAttachment> files, {String? caption, String? replyTo}) async {
    if (files.isEmpty) throw ArgumentError('files is empty');
    if (files.length > maxFilesPerMessage) throw ChatException('At most $maxFilesPerMessage files per message.', 400, code: 'too_many_files');
    for (final f in files) {
      _checkSize(f.bytes);
    }
    final uploaded = <ChatFile>[];
    for (final f in files) {
      uploaded.add(await uploadFile(f.bytes, f.name));
    }
    return _enqueue(threadId, text: caption, fileIds: [for (final f in uploaded) f.id], files: uploaded, replyTo: replyTo);
  }

  /// Upload a file (≤ [maxFileBytes]) and get its id for [send].
  Future<String> upload(Uint8List bytes, String fileName) async => (await uploadFile(bytes, fileName)).id;

  /// Upload a file (≤ [maxFileBytes]); the result's `id` goes in [send]'s `fileIds`.
  /// The server keeps an upload that is never sent for about a day.
  Future<ChatFile> uploadFile(Uint8List bytes, String fileName) async {
    _checkSize(bytes);
    final r = await _request('POST', '/uploads?filename=${Uri.encodeComponent(fileName)}', bytes: bytes) as Map;
    return ChatFile(
      id: r['id'] as String,
      name: r['name'] as String? ?? fileName,
      mime: r['mime'] as String? ?? 'application/octet-stream',
      size: (r['size'] as num?)?.toInt() ?? bytes.length,
      kind: r['kind'] as String? ?? 'document',
    );
  }

  static void _checkSize(Uint8List bytes) {
    if (bytes.isEmpty) throw ChatException('That file is empty.', 400, code: 'file_empty');
    if (bytes.length > maxFileBytes) throw ChatException('Files are at most 10 MB.', 413, code: 'file_too_large');
  }

  /// A working link to [file] of message [eventId]: its own link while that
  /// is valid for another minute, otherwise a freshly signed one. Null if the
  /// file is gone. The link needs no sign-in — don't share it.
  Future<String?> fileLink(String threadId, String eventId, ChatFile file) async {
    final exp = file.expiresAt;
    if (file.url != null && (exp == null || exp.isAfter(DateTime.now().add(const Duration(minutes: 1))))) return fileUrl(file);
    final fresh = await refreshFile(threadId, eventId, file.id);
    return fresh?.url == null ? null : fileUrl(fresh!);
  }

  /// Download [file] of message [eventId] (e.g. to save or share it).
  /// Throws a [ChatException] when it can't be fetched.
  Future<Uint8List> downloadFile(String threadId, String eventId, ChatFile file) async {
    final link = await fileLink(threadId, eventId, file);
    if (link == null) throw ChatException('This file is no longer available.', 404, code: 'not_found');
    final http.Response r;
    try {
      r = await _http.get(Uri.parse(link));
    } catch (e) {
      throw ChatException('$e', 0);
    }
    if (r.statusCode != 200) throw ChatException('Could not download the file.', r.statusCode);
    return r.bodyBytes;
  }

  Future<void> markRead(String threadId) async {
    final t = _threads[threadId];
    if (t == null || t.view.lastReadSeq >= t.lastSeq) return;
    final seq = t.lastSeq;
    t.view = t.view.copyWith(lastReadSeq: seq, unread: 0);
    _changes.add(null);
    await _request('POST', '/threads/${Uri.encodeComponent(threadId)}/read', body: {'seq': seq}).catchError((_) => null);
  }

  /// React to message [eventId] with one emoji — any emoji; one reaction per
  /// person, a new one replaces yours. `null` takes yours back. Shown at once
  /// (and undone if the server refuses — this then throws a [ChatException]).
  /// Everyone in the conversation sees it live; in a support chat, your team.
  Future<void> react(String threadId, String eventId, String? emoji) async {
    final t = _threads[threadId];
    final m = t?.events[eventId];
    final me = _user?.id;
    final clean = (emoji == null || emoji.trim().isEmpty) ? null : emoji.trim();
    if (t != null && m != null && me != null) {
      if (m.reactionOf(me) == clean) return;
      t.events[eventId] = _withReactions(m, [
        ...m.reactions.where((r) => !r.isBy(me)),
        if (clean != null) ChatReaction(emoji: clean, authorKind: 'user', authorId: me, authorName: _user?.name, at: DateTime.now()),
      ]);
      _changes.add(null);
    }
    final path = '/threads/${Uri.encodeComponent(threadId)}/messages/${Uri.encodeComponent(eventId)}/reaction';
    try {
      final r = clean == null ? await _request('DELETE', path) : await _request('PUT', path, body: {'emoji': clean});
      final list = r is Map ? r['reactions'] : null;
      final cur = _threads[threadId]?.events[eventId];
      if (list is List && cur != null) {
        _threads[threadId]!.events[eventId] = _withReactions(cur, [for (final x in list) ChatReaction.fromJson(Map<String, dynamic>.from(x as Map))]);
        _changes.add(null);
      }
    } catch (_) {
      // Put back what was there.
      final cur = _threads[threadId]?.events[eventId];
      if (m != null && cur != null) {
        _threads[threadId]!.events[eventId] = _withReactions(cur, m.reactions);
        _changes.add(null);
      }
      rethrow;
    }
  }

  void typing(String threadId, bool isTyping) {
    final last = _lastTyping[threadId];
    if (isTyping && last != null && DateTime.now().difference(last) < const Duration(milliseconds: 2500)) return;
    _lastTyping[threadId] = isTyping ? DateTime.now() : DateTime(0);
    if (_socket?.connected ?? false) {
      _socket!.emit('typing', {'threadId': threadId, 'typing': isTyping});
    } else {
      unawaited(_request('POST', '/threads/${Uri.encodeComponent(threadId)}/typing', body: {'typing': isTyping}).catchError((_) => null));
    }
  }

  Future<void> edit(String threadId, String eventId, String text) => _request('PATCH', '/threads/$threadId/messages/$eventId', body: {'text': text});
  Future<void> delete(String threadId, String eventId) => _request('DELETE', '/threads/$threadId/messages/$eventId');
  Future<void> rate(String threadId, int rating, {String? comment}) => _request('POST', '/threads/$threadId/rating', body: {'rating': rating, 'comment': ?comment});
  Future<void> endChat(String threadId) => _request('POST', '/threads/$threadId/end');
  Future<void> emailTranscript(String threadId, {String? email}) => _request('POST', '/threads/$threadId/transcript', body: {'email': ?email});
  Future<void> mute(String threadId, bool muted) => _request('POST', '/threads/$threadId/mute', body: {'muted': muted});
  Future<void> block(String userId, {bool blocked = true}) => _request(blocked ? 'POST' : 'DELETE', '/users/$userId/block');

  Future<void> leave(String threadId) async {
    await _request('POST', '/threads/$threadId/leave');
    _threads.remove(threadId);
    _changes.add(null);
  }

  /// Open (or start) a conversation with another signed-in user of your apps.
  Future<ChatThread> openDirect(String userId) async {
    final view = ChatThread.fromJson(Map<String, dynamic>.from(await _request('POST', '/threads/direct', body: {'userId': userId}) as Map));
    _upsert(view);
    await _catchUp(view.id);
    return _threads[view.id]!.view;
  }

  /// Name/email/phone (anonymous visitors), custom attributes and tags.
  Future<ChatUser> updateProfile({String? name, String? email, String? phone, Map<String, Object?>? attributes, List<String>? tags}) async {
    final r = await _request('PATCH', '/me', body: {
      'name': ?name,
      'email': ?email,
      'phone': ?phone,
      'attributes': ?attributes,
      'tags': ?tags,
    });
    return _user = ChatUser.fromJson(Map<String, dynamic>.from(r as Map));
  }

  /// A custom event shown to agents on the support conversation.
  Future<void> track(String name, [Map<String, Object>? metadata]) => _request('POST', '/me/events', body: {'name': name, 'metadata': ?metadata});

  /// Erase this user's chat data on the server (right to erasure).
  Future<void> eraseMyData() async {
    await _request('DELETE', '/me');
    _token = null;
    _outbox = [];
    _threads.clear();
    await _persist();
    stop();
  }

  // ── session ────────────────────────────────────────────────────────────

  Future<void> _boot() => _booting ??= () async {
        try {
          if (sessionToken != null) {
            _token = await sessionToken!();
            final s = await _raw('GET', '/sync', token: _token) as Map;
            _status = parseTeamStatus(s['status']);
            if (s['user'] is Map) _user = ChatUser.fromJson(Map<String, dynamic>.from(s['user'] as Map));
          } else {
            final path = apiKey != null ? '/app-session' : '/session';
            final s = await _raw('POST', path, body: {
              if (widgetKey != null) 'widgetKey': widgetKey,
              if (_token != null) 'token': _token,
              if (_identity != null) 'identity': _identity!.toJson(),
              if (locale != null) 'locale': locale,
            }) as Map;
            _token = s['token'] as String;
            _expiresAt = s['expiresAt'] == null ? null : DateTime.parse(s['expiresAt'] as String);
            _user = s['user'] == null ? null : ChatUser.fromJson(Map<String, dynamic>.from(s['user'] as Map));
            _status = parseTeamStatus(s['status']);
          }
          await _persist();
        } finally {
          _booting = null;
        }
      }();

  // ── sync ───────────────────────────────────────────────────────────────

  /// Bring every conversation up to date. Concurrent calls share one run.
  Future<void> sync() => _syncing ??= () async {
        try {
          final s = await _request('GET', '/sync') as Map;
          _status = parseTeamStatus(s['status']) ?? _status;
          if (s['user'] is Map) _user = ChatUser.fromJson(Map<String, dynamic>.from(s['user'] as Map));
          for (final raw in (s['threads'] as List)) {
            final view = ChatThread.fromJson(Map<String, dynamic>.from(raw as Map));
            final known = _threads[view.id];
            _upsert(view);
            if (known == null) {
              await _loadLatest(view.id);
            } else if (view.seq > known.lastSeq) {
              await _catchUp(view.id);
            }
          }
          _changes.add(null);
        } finally {
          _syncing = null;
        }
      }();

  void _upsert(ChatThread view) {
    final t = _threads[view.id];
    if (t == null) {
      _threads[view.id] = _Thread(view, view.seq);
    } else {
      t.view = view;
      t.countedTo = view.seq;
    }
  }

  Future<void> _loadLatest(String threadId) async {
    final t = _threads[threadId]!;
    final r = await _request('GET', '/threads/${Uri.encodeComponent(threadId)}/events?limit=50') as Map;
    final events = (r['events'] as List).map((e) => ChatEvent.fromJson(Map<String, dynamic>.from(e as Map))).toList();
    for (final e in events) {
      t.events[e.id] = e;
    }
    t.hasOlder = r['hasMore'] == true;
    t.lastSeq = events.isEmpty ? (r['seq'] as num).toInt() : events.map((e) => e.seq).reduce(max);
    if ((r['seq'] as num).toInt() > t.lastSeq) await _catchUp(threadId);
  }

  Future<void> _catchUp(String threadId) async {
    final t = _threads[threadId];
    if (t == null) return;
    for (var guard = 0; guard < 100; guard++) {
      final r = await _request('GET', '/threads/${Uri.encodeComponent(threadId)}/events?after=${t.lastSeq}&limit=200') as Map;
      final events = (r['events'] as List).map((e) => ChatEvent.fromJson(Map<String, dynamic>.from(e as Map))).toList();
      for (final e in events) {
        _apply(t, e);
      }
      if (r['hasMore'] != true || events.isEmpty) break;
    }
    _changes.add(null);
  }

  void _apply(_Thread t, ChatEvent e) {
    if (e.seq <= t.lastSeq && t.events.containsKey(e.id)) return;
    t.lastSeq = max(t.lastSeq, e.seq);
    final target = e.data?['target'] as String?;
    if (e.type == 'reaction' && target != null) {
      final m = t.events[target];
      if (m != null && m.deletedAt == null) {
        final by = ChatReaction(emoji: '', authorKind: e.authorKind, authorId: e.authorId);
        t.events[target] = _withReactions(m, [
          ...m.reactions.where((r) => r.key != by.key),
          if (e.data?['emoji'] is String && (e.data!['emoji'] as String).isNotEmpty)
            ChatReaction(emoji: e.data!['emoji'] as String, authorKind: e.authorKind, authorId: e.authorId, authorName: e.authorName, at: e.createdAt),
        ]);
      }
      _changes.add(null);
      return;
    }
    if ((e.type == 'edit' || e.type == 'delete') && target != null) {
      final m = t.events[target];
      if (m != null) {
        t.events[target] = e.type == 'edit' ? ChatEvent.revised(m, text: e.text, editedAt: e.createdAt) : ChatEvent.revised(m, text: null, deletedAt: e.createdAt, clearData: true);
      }
      _changes.add(null);
      return;
    }
    t.events[e.id] = e;
    final mine = e.authorKind == 'user' && e.authorId == _user?.id;
    if (mine && e.clientId != null) {
      final before = _outbox.length;
      _outbox.removeWhere((p) => p.clientId == e.clientId);
      if (_outbox.length != before) unawaited(_persist());
    }
    if (e.type == 'message') {
      t.view = t.view.copyWith(unread: t.view.unread + (!mine && e.seq > t.countedTo ? 1 : 0), lastMessageAt: e.createdAt, seq: max(t.view.seq, e.seq));
    }
    if (e.type == 'system' && e.data?['code'] == 'chat_ended') t.view = t.view.copyWith(status: 'ended');
    _messages.add(e);
    _changes.add(null);
  }

  static ChatEvent _withReactions(ChatEvent m, List<ChatReaction> reactions) => ChatEvent.revised(
        m,
        text: m.text,
        editedAt: m.editedAt,
        deletedAt: m.deletedAt,
        data: {...?m.data, 'reactions': [for (final r in reactions) r.toJson()]},
      );

  // ── outbox ─────────────────────────────────────────────────────────────

  Future<void> _flush() async {
    if (_flushing || _stopped) return;
    _flushing = true;
    final done = <String>{};
    try {
      while (true) {
        final p = _outbox.where((x) => !x.failed && !done.contains(x.clientId)).firstOrNull;
        if (p == null) break;
        done.add(p.clientId);
        try {
          final raw = await _request('POST', '/threads/${Uri.encodeComponent(p.threadId)}/messages', body: {
            if (p.text != null) 'text': p.text,
            if (p.fileIds.isNotEmpty) 'fileIds': p.fileIds,
            'clientId': p.clientId,
            if (p.replyTo != null) 'replyTo': p.replyTo,
          });
          final ev = ChatEvent.fromJson(Map<String, dynamic>.from(raw as Map));
          _outbox.removeWhere((x) => x.clientId == p.clientId);
          await _persist();
          var t = _threads[ev.threadId];
          if (t == null) {
            await sync().catchError((_) {});
            t = _threads[ev.threadId];
          }
          if (t != null) {
            if (ev.seq == t.lastSeq + 1) {
              _apply(t, ev);
            } else {
              await _catchUp(ev.threadId).catchError((_) {});
            }
          }
          _backoff = const Duration(seconds: 1);
          _changes.add(null);
        } on ChatException catch (e) {
          if (e.retryable) {
            _flushTimer?.cancel();
            _flushTimer = Timer(e.retryAfter != null ? Duration(seconds: e.retryAfter!) : _backoff, () => unawaited(_flush()));
            _backoff = Duration(milliseconds: min(_backoff.inMilliseconds * 2, 30000));
            return;
          }
          p.failed = true;
          p.error = e.message;
          _changes.add(null);
        }
      }
    } finally {
      _flushing = false;
    }
  }

  // ── socket ─────────────────────────────────────────────────────────────

  void _connect() {
    if (_socket != null || _stopped) return;
    _setConnection(ChatConnection.connecting);
    final s = io.io(
      '$baseUrl/livechat',
      io.OptionBuilder()
          .setTransports(['websocket', 'polling'])
          .enableForceNew()
          .disableAutoConnect()
          .setAuthFn((cb) => cb({'token': _token}))
          .setReconnectionDelay(1000)
          .setReconnectionDelayMax(15000)
          .build(),
    );
    s.on('ready', (_) {
      _setConnection(ChatConnection.connected);
      _emitViewing();
      unawaited(sync().catchError((_) {}));
      unawaited(_flush());
    });
    s.onDisconnect((reason) {
      _setConnection(ChatConnection.reconnecting);
      if (reason == 'io server disconnect' && !_stopped) unawaited(_renew());
    });
    s.onConnectError((err) {
      _setConnection(ChatConnection.reconnecting);
      if (RegExp('token|revoked|widget_gone|unauthorized').hasMatch('$err')) unawaited(_renew());
    });
    s.on('revoked', (_) => unawaited(_renew()));
    s.on('event', (data) {
      final ChatEvent e;
      try {
        e = ChatEvent.fromJson(Map<String, dynamic>.from(data as Map));
      } catch (err) {
        NexusLog.warn('chat: unreadable event: $err');
        return;
      }
      final t = _threads[e.threadId];
      if (t == null) {
        unawaited(sync().catchError((_) {}));
      } else if (e.seq == t.lastSeq + 1) {
        _apply(t, e);
      } else if (e.seq > t.lastSeq + 1) {
        unawaited(_catchUp(e.threadId).catchError((_) {}));
      }
    });
    s.on('thread', (_) => unawaited(sync().catchError((_) {})));
    s.on('typing', (data) {
      final m = Map<String, dynamic>.from(data as Map);
      final author = Map<String, dynamic>.from(m['author'] as Map);
      if (author['kind'] == 'user' && author['id'] == _user?.id) return;
      _typing.add((threadId: m['threadId'] as String, name: author['name'] as String?, typing: m['typing'] == true));
    });
    s.on('read', (data) {
      final m = Map<String, dynamic>.from(data as Map);
      final t = _threads[m['threadId']];
      if (t == null) return;
      final seq = (m['seq'] as num).toInt();
      t.view = t.view.copyWith(reads: {...t.view.reads, if (m['team'] == true) 'team': seq else if (m['userId'] != null) m['userId'] as String: seq});
      _changes.add(null);
    });
    _socket = s;
    s.connect();
  }

  Future<void>? _renewing;
  Future<void> _renew() => _renewing ??= () async {
        try {
          await _boot();
          _reconnect();
        } catch (e) {
          NexusLog.warn('chat: session renewal failed, retrying: $e');
          Timer(const Duration(seconds: 15), () => unawaited(_renew()));
        } finally {
          _renewing = null;
        }
      }();

  void _reconnect() {
    final s = _socket;
    if (s == null) return;
    s.disconnect();
    s.connect();
  }

  void _setConnection(ChatConnection c) {
    if (c == _connection) return;
    _connection = c;
    _connectionCtl.add(c);
  }

  // ── transport ──────────────────────────────────────────────────────────

  Future<Object?> _request(String method, String path, {Map<String, Object?>? body, Uint8List? bytes}) async {
    if (_token == null) await _boot();
    try {
      return await _raw(method, path, body: body, bytes: bytes, token: _token);
    } on ChatException catch (e) {
      if (e.status != 401) rethrow;
      await _boot();
      return _raw(method, path, body: body, bytes: bytes, token: _token);
    }
  }

  Future<Object?> _raw(String method, String path, {Map<String, Object?>? body, Uint8List? bytes, String? token}) async {
    final uri = Uri.parse('$baseUrl/partner/livechat/v1$path');
    final encoded = bytes ?? (body == null ? null : utf8.encode(jsonEncode(body)));
    // The x-api-key boot carries the app's identity like every other Nexus
    // request, so keys restricted to apps (basic or Shield-attested) accept it.
    final keyed = path == '/app-session' && apiKey != null;
    Future<http.Response> send({bool refreshShield = false}) async {
      final req = http.Request(method, uri);
      if (token != null) req.headers['authorization'] = 'Bearer $token';
      if (keyed) {
        req.headers['x-api-key'] = apiKey!;
        req.headers.addAll(await NexusAppIdentity.load());
        req.headers.addAll(await NexusShieldSigning.headers(method, uri, body: encoded, forceRefresh: refreshShield));
      }
      if (encoded != null) {
        req.headers['content-type'] = bytes != null ? 'application/octet-stream' : 'application/json';
        req.bodyBytes = encoded;
      }
      return http.Response.fromStream(await _http.send(req).timeout(const Duration(seconds: 30)));
    }

    http.Response res;
    Object? json;
    try {
      res = await send();
      json = _decode(res.body);
      final restricted = keyed ? NexusShieldSigning.restrictionReason(res.statusCode, json) : null;
      if ((restricted == 'shield_token_required' || restricted == 'shield_token_invalid') && await NexusShieldSigning.activate()) {
        res = await send(refreshShield: restricted == 'shield_token_invalid');
        json = _decode(res.body);
      }
    } catch (e) {
      throw ChatException('Network error: $e', 0, code: 'network');
    }
    if (res.statusCode >= 400) {
      final err = json is Map ? json['error'] : null;
      throw ChatException(
        err is Map ? '${err['message']}' : 'HTTP ${res.statusCode}',
        res.statusCode,
        code: err is Map ? err['code'] as String? : null,
        retryAfter: err is Map && err['details'] is Map ? ((err['details'] as Map)['retryAfter'] as num?)?.toInt() : null,
      );
    }
    return json;
  }

  static Object? _decode(String body) {
    try {
      return body.isEmpty ? null : jsonDecode(body);
    } catch (_) {
      return null;
    }
  }

  // ── storage ────────────────────────────────────────────────────────────

  Future<void> _restore() async {
    try {
      final raw = (await SharedPreferences.getInstance()).getString(_storageKey);
      if (raw == null) return;
      final s = jsonDecode(raw) as Map;
      if (sessionToken == null) _token = s['token'] as String?;
      _outbox = ((s['outbox'] as List?) ?? const []).map((p) => PendingMessage.fromJson(Map<String, dynamic>.from(p as Map))).toList();
    } catch (_) {
      /* corrupt: start clean */
    }
  }

  Future<void> _persist() async {
    try {
      final keep = _outbox.length > 100 ? _outbox.sublist(_outbox.length - 100) : _outbox;
      await (await SharedPreferences.getInstance())
          .setString(_storageKey, jsonEncode({'token': sessionToken == null ? _token : null, 'outbox': keep.map((p) => p.toJson()).toList()}));
    } catch (_) {
      /* storage unavailable: the in-memory copy still works */
    }
  }

  static final _rand = Random.secure();
  static String _newId() => List.generate(16, (_) => _rand.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
}
