/// Ready-made Live Chat UI.
///
///   * [NexusChatScreen.open] (or `Nexus.instance.openChat`) — push a full
///     chat screen with one call
///   * [NexusChatView] — the same chat as a widget, for your own page,
///     bottom sheet or tab
///   * [NexusChat] — no UI at all, for a completely custom design
///
/// Your server decides who may chat where: it hands the app a
/// [NexusChatTicket] (the conversation id and a chat session for this user).
library;

import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';

import '../nexus.dart';
import 'chat_client.dart';
import 'chat_models.dart';
import 'chat_composer.dart';
import 'voice_message.dart';
import '../../l10n/nexus_localizations.dart';
import '../l10n.dart';

/// What your server returns for "open this chat": the conversation and a
/// session for the current user (`POST /partner/livechat/server/sessions`).
class NexusChatTicket {
  const NexusChatTicket({required this.threadId, required this.sessionToken, this.title, this.subtitle, this.avatarUrl});

  /// Reads `thread_id`/`threadId`, `session_token`/`sessionToken` and, when
  /// present, `peer_name`/`title`, `subtitle`, `peer_avatar_url`/`avatarUrl`.
  factory NexusChatTicket.fromJson(Map<String, dynamic> j) => NexusChatTicket(
        threadId: (j['thread_id'] ?? j['threadId']) as String,
        sessionToken: (j['session_token'] ?? j['sessionToken']) as String,
        title: (j['peer_name'] ?? j['title']) as String?,
        subtitle: j['subtitle'] as String?,
        avatarUrl: (j['peer_avatar_url'] ?? j['avatarUrl']) as String?,
      );

  final String threadId;
  final String sessionToken;
  final String? title;
  final String? subtitle;
  final String? avatarUrl;
}

/// Colours of the chat UI. Anything left null follows the app's [ThemeData].
class NexusChatTheme {
  const NexusChatTheme({
    this.primary,
    this.onPrimary,
    this.background,
    this.surface,
    this.text,
    this.mutedText,
    this.error,
    this.bubbleRadius = 18,
  });

  final Color? primary;
  final Color? onPrimary;
  final Color? background;
  final Color? surface;
  final Color? text;
  final Color? mutedText;
  final Color? error;
  final double bubbleRadius;

  _ResolvedTheme _resolve(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return _ResolvedTheme(
      primary: primary ?? cs.primary,
      onPrimary: onPrimary ?? cs.onPrimary,
      background: background ?? cs.surface,
      surface: surface ?? cs.surfaceContainerHighest,
      text: text ?? cs.onSurface,
      mutedText: mutedText ?? cs.onSurfaceVariant,
      error: error ?? cs.error,
      radius: bubbleRadius,
    );
  }
}

class _ResolvedTheme {
  const _ResolvedTheme({required this.primary, required this.onPrimary, required this.background, required this.surface, required this.text, required this.mutedText, required this.error, required this.radius});
  final Color primary, onPrimary, background, surface, text, mutedText, error;
  final double radius;
}

/// The chat UI's words, from the SDK's ARB files (`lib/l10n/nexus_<lang>.arb`,
/// keys `chat…`; see the README there to add a language). [NexusChatStrings.of]
/// picks the app's language; change any text with [copyWith].
class NexusChatStrings {
  const NexusChatStrings({
    required this.chat,
    required this.typing,
    required this.connecting,
    required this.empty,
    required this.hint,
    required this.sending,
    required this.sent,
    required this.seen,
    required this.notSent,
    required this.error,
    required this.retry,
    required this.call,
    this.recordVoice,
    this.recording,
    this.cancelRecording,
    this.send,
    this.voiceMessage,
    this.play,
    this.pause,
    this.micDenied,
    this.voiceNotSent,
    this.voiceUnavailable,
    this.slideToCancel,
    this.holdToRecord,
    this.pauseRecording,
    this.resumeRecording,
    this.deleteRecording,
  });

  factory NexusChatStrings.fromLocalizations(NexusLocalizations l) => NexusChatStrings(
        chat: l.chatTitle,
        typing: l.chatTyping,
        connecting: l.chatConnecting,
        empty: l.chatEmpty,
        hint: l.chatHint,
        sending: l.chatSending,
        sent: l.chatSent,
        seen: l.chatSeen,
        notSent: l.chatNotSent,
        error: l.chatError,
        retry: l.chatRetry,
        call: l.chatCall,
        recordVoice: l.chatRecordVoice,
        recording: l.chatRecording,
        cancelRecording: l.chatCancelRecording,
        send: l.chatSend,
        voiceMessage: l.chatVoiceMessage,
        play: l.chatPlay,
        pause: l.chatPause,
        micDenied: l.chatMicDenied,
        voiceNotSent: l.chatVoiceNotSent,
        voiceUnavailable: l.chatVoiceUnavailable,
        slideToCancel: l.chatSlideToCancel,
        holdToRecord: l.chatHoldToRecord,
        pauseRecording: l.chatPauseRecording,
        resumeRecording: l.chatResumeRecording,
        deleteRecording: l.chatDeleteRecording,
      );

  final String chat, typing, connecting, empty, hint, sending, sent, seen, notSent, error, retry, call;

  /// Voice messages and buttons. Null means the SDK's translation for the app's language.
  final String? recordVoice, recording, cancelRecording, send, voiceMessage, play, pause, micDenied, voiceNotSent, voiceUnavailable;
  final String? slideToCancel, holdToRecord, pauseRecording, resumeRecording, deleteRecording;

  /// These texts with every unset one taken from [defaults].
  NexusChatStrings _orDefaults(NexusChatStrings defaults) => copyWith(
        recordVoice: recordVoice ?? defaults.recordVoice,
        recording: recording ?? defaults.recording,
        cancelRecording: cancelRecording ?? defaults.cancelRecording,
        send: send ?? defaults.send,
        voiceMessage: voiceMessage ?? defaults.voiceMessage,
        play: play ?? defaults.play,
        pause: pause ?? defaults.pause,
        micDenied: micDenied ?? defaults.micDenied,
        voiceNotSent: voiceNotSent ?? defaults.voiceNotSent,
        voiceUnavailable: voiceUnavailable ?? defaults.voiceUnavailable,
        slideToCancel: slideToCancel ?? defaults.slideToCancel,
        holdToRecord: holdToRecord ?? defaults.holdToRecord,
        pauseRecording: pauseRecording ?? defaults.pauseRecording,
        resumeRecording: resumeRecording ?? defaults.resumeRecording,
        deleteRecording: deleteRecording ?? defaults.deleteRecording,
      );

  /// The texts for the app's language. Works without any setup (see [NexusText]).
  static NexusChatStrings of(BuildContext context) => NexusChatStrings.fromLocalizations(NexusText.of(context));

  /// The texts for [locale] (`ku` is treated as Sorani, `ckb`; no translation → English).
  static NexusChatStrings forLocale(Locale locale) => NexusChatStrings.fromLocalizations(NexusText.forLocale(locale));

  NexusChatStrings copyWith({
    String? chat,
    String? typing,
    String? connecting,
    String? empty,
    String? hint,
    String? sending,
    String? sent,
    String? seen,
    String? notSent,
    String? error,
    String? retry,
    String? call,
    String? recordVoice,
    String? recording,
    String? cancelRecording,
    String? send,
    String? voiceMessage,
    String? play,
    String? pause,
    String? micDenied,
    String? voiceNotSent,
    String? voiceUnavailable,
    String? slideToCancel,
    String? holdToRecord,
    String? pauseRecording,
    String? resumeRecording,
    String? deleteRecording,
  }) =>
      NexusChatStrings(
        chat: chat ?? this.chat,
        typing: typing ?? this.typing,
        connecting: connecting ?? this.connecting,
        empty: empty ?? this.empty,
        hint: hint ?? this.hint,
        sending: sending ?? this.sending,
        sent: sent ?? this.sent,
        seen: seen ?? this.seen,
        notSent: notSent ?? this.notSent,
        error: error ?? this.error,
        retry: retry ?? this.retry,
        call: call ?? this.call,
        recordVoice: recordVoice ?? this.recordVoice,
        recording: recording ?? this.recording,
        cancelRecording: cancelRecording ?? this.cancelRecording,
        send: send ?? this.send,
        voiceMessage: voiceMessage ?? this.voiceMessage,
        play: play ?? this.play,
        pause: pause ?? this.pause,
        micDenied: micDenied ?? this.micDenied,
        voiceNotSent: voiceNotSent ?? this.voiceNotSent,
        voiceUnavailable: voiceUnavailable ?? this.voiceUnavailable,
        slideToCancel: slideToCancel ?? this.slideToCancel,
        holdToRecord: holdToRecord ?? this.holdToRecord,
        pauseRecording: pauseRecording ?? this.pauseRecording,
        resumeRecording: resumeRecording ?? this.resumeRecording,
        deleteRecording: deleteRecording ?? this.deleteRecording,
      );
}

/// A full-screen chat: an app bar (name, avatar, "typing…") over a [NexusChatView].
///
///   * `NexusChatScreen.open(context, ticket: …)` — from a server ticket
///   * `NexusChatScreen.openThread(context, chat: myChat, threadId: id)` — on a
///     [NexusChat] you already run
class NexusChatScreen extends StatefulWidget {
  const NexusChatScreen({super.key, required NexusChat this.chat, required String this.threadId, this.title, this.subtitle, this.avatarUrl, this.theme, this.strings, this.onCall, this.callIcon, this.actions})
      : ticket = null,
        baseUrl = null,
        errorText = null;

  const NexusChatScreen.ticket({super.key, required Future<NexusChatTicket> Function() this.ticket, this.baseUrl, this.title, this.subtitle, this.avatarUrl, this.theme, this.strings, this.errorText, this.onCall, this.callIcon, this.actions})
      : chat = null,
        threadId = null;

  final NexusChat? chat;
  final String? threadId;
  final Future<NexusChatTicket> Function()? ticket;
  final String? baseUrl;

  /// Shown in the app bar; for a ticket, the ticket's own title/avatar are used when these are null.
  final String? title;
  final String? subtitle;
  final String? avatarUrl;
  final NexusChatTheme? theme;
  final NexusChatStrings? strings;
  final String Function(Object error)? errorText;

  /// Shows a call button in the app bar. You decide where it goes — a phone
  /// call, WhatsApp, or Nexus Voice (`Nexus.instance.voice.placeCall(...)`).
  final VoidCallback? onCall;

  /// The call button's icon (default: a phone). E.g. your WhatsApp logo when
  /// [onCall] opens WhatsApp.
  final Widget? callIcon;

  /// More app-bar buttons, after the call button.
  final List<Widget>? actions;

  /// Push a chat screen. [ticket] is called to open the chat (and again when
  /// the session needs renewing) — usually one request to your server.
  static Future<void> open(
    BuildContext context, {
    required Future<NexusChatTicket> Function() ticket,
    String? baseUrl,
    String? title,
    String? subtitle,
    String? avatarUrl,
    NexusChatTheme? theme,
    NexusChatStrings? strings,
    String Function(Object error)? errorText,
    VoidCallback? onCall,
    Widget? callIcon,
    List<Widget>? actions,
  }) =>
      Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => NexusChatScreen.ticket(ticket: ticket, baseUrl: baseUrl, title: title, subtitle: subtitle, avatarUrl: avatarUrl, theme: theme, strings: strings, errorText: errorText, onCall: onCall, callIcon: callIcon, actions: actions),
      ));

  /// Push a chat screen for a conversation of a [NexusChat] you run yourself.
  static Future<void> openThread(BuildContext context, {required NexusChat chat, required String threadId, String? title, String? subtitle, String? avatarUrl, NexusChatTheme? theme, NexusChatStrings? strings, VoidCallback? onCall, Widget? callIcon, List<Widget>? actions}) =>
      Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => NexusChatScreen(chat: chat, threadId: threadId, title: title, subtitle: subtitle, avatarUrl: avatarUrl, theme: theme, strings: strings, onCall: onCall, callIcon: callIcon, actions: actions),
      ));

  @override
  State<NexusChatScreen> createState() => _NexusChatScreenState();
}

class _NexusChatScreenState extends State<NexusChatScreen> {
  final _typing = ValueNotifier<bool>(false);
  NexusChatTicket? _first;
  late final NexusChatView _view = widget.chat != null
      ? NexusChatView(chat: widget.chat!, threadId: widget.threadId!, theme: widget.theme, strings: widget.strings, onPeerTyping: (t) => _typing.value = t)
      : NexusChatView.ticket(
          ticket: () async {
            final t = await widget.ticket!();
            if (_first == null && mounted) setState(() => _first = t);
            return t;
          },
          baseUrl: widget.baseUrl,
          theme: widget.theme,
          strings: widget.strings,
          errorText: widget.errorText,
          onPeerTyping: (t) => _typing.value = t,
        );

  @override
  void dispose() {
    _typing.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final th = (widget.theme ?? const NexusChatTheme())._resolve(context);
    final s = widget.strings ?? NexusChatStrings.of(context);
    final name = (widget.title ?? _first?.title)?.trim();
    final subtitle = widget.subtitle ?? _first?.subtitle;
    final avatar = widget.avatarUrl ?? _first?.avatarUrl;
    return Scaffold(
      backgroundColor: th.background,
      appBar: AppBar(
        backgroundColor: th.background,
        surfaceTintColor: th.background,
        foregroundColor: th.text,
        titleSpacing: 0,
        actions: [
          if (widget.onCall != null)
            IconButton(
              tooltip: s.call,
              onPressed: widget.onCall,
              icon: widget.callIcon ?? Icon(Iconsax.call_copy, color: th.primary),
            ),
          ...?widget.actions,
          const SizedBox(width: 4),
        ],
        title: Row(
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: th.surface,
              backgroundImage: (avatar?.isNotEmpty ?? false) ? NetworkImage(avatar!) : null,
              child: (avatar?.isNotEmpty ?? false) ? null : Text((name?.isNotEmpty ?? false) ? name!.characters.first.toUpperCase() : '?', style: TextStyle(color: th.text)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text((name?.isNotEmpty ?? false) ? name! : s.chat, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: th.text)),
                  ValueListenableBuilder<bool>(
                    valueListenable: _typing,
                    builder: (_, typing, _) => (!typing && (subtitle == null || subtitle.isEmpty))
                        ? const SizedBox.shrink()
                        : Text(typing ? s.typing : subtitle!, style: TextStyle(fontSize: 12, color: typing ? th.primary : th.mutedText)),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      body: SafeArea(top: false, child: _view),
    );
  }
}

/// One conversation: messages, typing, seen ticks, offline banner and a
/// composer. Embed it anywhere.
///
///   * `NexusChatView(chat: myChat, threadId: id)` — you own the [NexusChat]
///     (started, shared between screens, stopped by you)
///   * `NexusChatView.ticket(ticket: …)` — the view opens and closes its own
///     chat from a ticket your server returns
class NexusChatView extends StatefulWidget {
  const NexusChatView({super.key, required NexusChat this.chat, required String this.threadId, this.theme, this.strings, this.onPeerTyping})
      : ticket = null,
        baseUrl = null,
        errorText = null;

  const NexusChatView.ticket({super.key, required Future<NexusChatTicket> Function() this.ticket, this.baseUrl, this.theme, this.strings, this.errorText, this.onPeerTyping})
      : chat = null,
        threadId = null;

  final NexusChat? chat;
  final String? threadId;
  final Future<NexusChatTicket> Function()? ticket;
  final String? baseUrl;
  final NexusChatTheme? theme;
  final NexusChatStrings? strings;

  /// Turn an error from [ticket] into text for the user (e.g. your API's message).
  final String Function(Object error)? errorText;

  /// The other side started/stopped typing (e.g. to show it in your own app bar).
  final void Function(bool typing)? onPeerTyping;

  @override
  State<NexusChatView> createState() => _NexusChatViewState();
}

class _NexusChatViewState extends State<NexusChatView> with WidgetsBindingObserver {
  NexusChat? _chat;
  bool _ownsChat = false;
  String? _threadId;
  String? _error;
  Timer? _typingTimer;
  final _subs = <StreamSubscription<dynamic>>[];
  final _input = TextEditingController();
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_open());
  }

  Future<void> _open() async {
    setState(() => _error = null);
    try {
      if (widget.chat != null) {
        _attach(widget.chat!, widget.threadId!);
        return;
      }
      final first = await widget.ticket!();
      String? pending = first.sessionToken;
      final chat = NexusChat(
        baseUrl: widget.baseUrl ?? Nexus.instance.config.httpBase,
        sessionToken: () async {
          final t = pending;
          if (t != null) {
            pending = null;
            return t;
          }
          return (await widget.ticket!()).sessionToken;
        },
        storageKey: 'nexus.chat.thread.${first.threadId}',
      );
      _ownsChat = true;
      _attach(chat, first.threadId);
      await chat.start();
      _refresh();
    } catch (e) {
      debugPrint('NexusChatView: could not open the chat: $e');
      if (mounted) setState(() => _error = widget.errorText?.call(e) ?? '');
    }
  }

  void _attach(NexusChat chat, String threadId) {
    _chat = chat;
    _threadId = threadId;
    _subs
      ..add(chat.changes.listen((_) => _refresh()))
      ..add(chat.connection$.listen((_) => _refresh()))
      ..add(chat.typing$.listen((t) {
        if (t.threadId != _threadId) return;
        _typingTimer?.cancel();
        widget.onPeerTyping?.call(t.typing);
        if (t.typing) _typingTimer = Timer(const Duration(seconds: 8), () => widget.onPeerTyping?.call(false));
      }));
    _refresh();
  }

  void _refresh() {
    if (!mounted) return;
    setState(() {});
    final id = _resolvedThreadId;
    final visible = WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
    if (id != null && visible) unawaited(_chat?.markRead(id));
    _reportViewing();
  }

  String? _reported;

  /// Tell Live Chat which conversation is on screen: no notifications for it
  /// while it's open (and its notification is removed).
  void _reportViewing() {
    final visible = WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
    final id = visible && mounted ? _resolvedThreadId : null;
    if (id == _reported) return;
    _reported = id;
    _chat?.viewing(id);
  }

  /// `support` resolves to the real conversation once it exists.
  String? get _resolvedThreadId => _threadId == 'support' ? _chat?.supportThread?.id : _threadId;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refresh();
    } else {
      _reportViewing(); // in the background: notify again
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    for (final s in _subs) {
      unawaited(s.cancel());
    }
    _typingTimer?.cancel();
    if (_reported != null) _chat?.viewing(null);
    if (_ownsChat) _chat?.stop();
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _send() {
    final text = _input.text.trim();
    final chat = _chat;
    final id = _threadId;
    if (text.isEmpty || chat == null || id == null) return;
    chat.send(id, text: text);
    final resolved = _resolvedThreadId;
    if (resolved != null) chat.typing(resolved, false);
    _input.clear();
    _refresh();
    if (_scroll.hasClients) unawaited(_scroll.animateTo(0, duration: const Duration(milliseconds: 200), curve: Curves.easeOut));
  }

  Future<void> _sendVoice(Uint8List bytes) async {
    final chat = _chat;
    final id = _threadId;
    if (chat == null || id == null) return;
    await chat.sendVoice(id, bytes);
    if (_scroll.hasClients) unawaited(_scroll.animateTo(0, duration: const Duration(milliseconds: 200), curve: Curves.easeOut));
  }

  @override
  Widget build(BuildContext context) {
    final th = (widget.theme ?? const NexusChatTheme())._resolve(context);
    final defaults = NexusChatStrings.of(context);
    final s = (widget.strings ?? defaults)._orDefaults(defaults);
    final chat = _chat;
    final id = _resolvedThreadId;
    final me = chat?.user?.id;
    final thread = id == null ? null : chat?.conversations.where((c) => c.id == id).firstOrNull;
    final messages = (id == null || chat == null) ? const <ChatEvent>[] : chat.messages(id).where((m) => m.type == 'message').toList();
    final pending = (chat == null || _threadId == null) ? const <PendingMessage>[] : chat.pending(id ?? _threadId!);
    final peerRead = thread == null ? 0 : thread.reads.entries.where((e) => e.key != me).fold<int>(0, (a, e) => e.value > a ? e.value : a);
    final offline = chat != null && chat.connection != ChatConnection.connected;

    return ColoredBox(
      color: th.background,
      child: Column(
        children: [
          if (offline && _error == null)
            Container(
              width: double.infinity,
              color: th.surface,
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Text(s.connecting, textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: th.mutedText)),
            ),
          Expanded(
            child: _error != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(_error!.isEmpty ? s.error : '${s.error}\n$_error', textAlign: TextAlign.center, style: TextStyle(color: th.mutedText)),
                          const SizedBox(height: 12),
                          TextButton(onPressed: _open, child: Text(s.retry, style: TextStyle(color: th.primary))),
                        ],
                      ),
                    ),
                  )
                : chat == null
                    ? Center(child: CircularProgressIndicator(color: th.primary))
                    : messages.isEmpty && pending.isEmpty
                        ? Center(child: Padding(padding: const EdgeInsets.all(32), child: Text(s.empty, textAlign: TextAlign.center, style: TextStyle(color: th.mutedText))))
                        : ListView(
                            controller: _scroll,
                            reverse: true,
                            padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
                            children: [
                              for (final p in pending.reversed)
                                _Bubble(theme: th, text: p.text ?? '🎤 ${s.voiceMessage}', mine: true, footer: p.failed ? ((p.error?.isNotEmpty ?? false) ? '${s.notSent}\n${p.error}' : s.notSent) : s.sending, failed: p.failed, onTap: p.failed ? () => chat.retry(p.clientId) : null),
                              for (final m in messages.reversed)
                                _Bubble(
                                  theme: th,
                                  text: m.deletedAt != null ? '—' : [m.text, ...m.files.where((f) => !f.isAudio).map((f) => '📎 ${f.name}')].whereType<String>().join('\n'),
                                  attachments: [
                                    if (m.deletedAt == null && id != null)
                                      for (final f in m.files.where((f) => f.isAudio))
                                        VoiceMessagePlayer(
                                          key: ValueKey('voice-${m.id}-${f.id}'),
                                          chat: chat,
                                          threadId: id,
                                          eventId: m.id,
                                          file: f,
                                          color: m.authorKind == 'user' && m.authorId == me ? th.onPrimary : th.primary,
                                          trackColor: (m.authorKind == 'user' && m.authorId == me ? th.onPrimary : th.text).withValues(alpha: 0.25),
                                          playLabel: s.play!,
                                          pauseLabel: s.pause!,
                                          errorText: s.voiceUnavailable!,
                                        ),
                                  ],
                                  mine: m.authorKind == 'user' && m.authorId == me,
                                  author: m.authorKind == 'user' && m.authorId == me ? null : _authorLabel(m, thread),
                                  footer: _footer(m, me, peerRead, s),
                                ),
                            ],
                          ),
          ),
          if (_error == null)
            ChatComposer(
              controller: _input,
              enabled: chat != null,
              style: ChatComposerStyle(primary: th.primary, onPrimary: th.onPrimary, surface: th.surface, text: th.text, muted: th.mutedText, error: th.error),
              texts: ChatComposerTexts(
                hint: s.hint,
                send: s.send!,
                recordVoice: s.recordVoice!,
                slideToCancel: s.slideToCancel!,
                holdToRecord: s.holdToRecord!,
                pauseRecording: s.pauseRecording!,
                resumeRecording: s.resumeRecording!,
                deleteRecording: s.deleteRecording!,
                micDenied: s.micDenied!,
                voiceNotSent: s.voiceNotSent!,
              ),
              onChanged: (v) {
                final rid = _resolvedThreadId;
                if (rid != null) chat?.typing(rid, v.isNotEmpty);
              },
              onSendText: _send,
              onSendVoice: _sendVoice,
            ),
        ],
      ),
    );
  }

  /// In a group, other people's bubbles carry their name; in a 1:1 chat, nothing.
  String? _authorLabel(ChatEvent m, ChatThread? thread) {
    if (thread == null || thread.members.length <= 2 && m.authorKind == 'user') return null;
    return m.authorName;
  }

  String _footer(ChatEvent m, String? me, int peerRead, NexusChatStrings s) {
    final t = m.createdAt.toLocal();
    final time = '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
    if (!(m.authorKind == 'user' && m.authorId == me)) return time;
    return '$time · ${peerRead >= m.seq ? s.seen : s.sent}';
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.theme, required this.text, required this.mine, required this.footer, this.author, this.failed = false, this.onTap, this.attachments = const []});

  final _ResolvedTheme theme;
  final String text;

  /// Shown above the text — voice messages.
  final List<Widget> attachments;
  final bool mine;
  final String footer;
  final String? author;
  final bool failed;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final r = Radius.circular(theme.radius);
    const small = Radius.circular(4);
    return Align(
      alignment: mine ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.78),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Column(
            crossAxisAlignment: mine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
            children: [
              if (author != null && author!.isNotEmpty)
                Padding(padding: const EdgeInsetsDirectional.only(start: 6, bottom: 2), child: Text(author!, style: TextStyle(fontSize: 11, color: theme.mutedText))),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                decoration: BoxDecoration(
                  color: mine ? (failed ? theme.surface : theme.primary) : theme.surface,
                  borderRadius: BorderRadiusDirectional.only(topStart: r, topEnd: r, bottomStart: mine ? r : small, bottomEnd: mine ? small : r),
                ),
                child: attachments.isEmpty
                    ? SelectableText(text, style: TextStyle(fontSize: 15, color: mine && !failed ? theme.onPrimary : theme.text))
                    : Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ...attachments,
                          if (text.isNotEmpty) SelectableText(text, style: TextStyle(fontSize: 15, color: mine && !failed ? theme.onPrimary : theme.text)),
                        ],
                      ),
              ),
              const SizedBox(height: 2),
              GestureDetector(onTap: onTap, child: Text(footer, style: TextStyle(fontSize: 11, color: failed ? theme.error : theme.mutedText))),
            ],
          ),
        ),
      ),
    );
  }
}
