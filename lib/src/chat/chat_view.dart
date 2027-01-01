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

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';

import '../nexus.dart';
import 'chat_client.dart';
import 'chat_files.dart';
import 'chat_links.dart';
import 'chat_models.dart';
import 'chat_composer.dart';
import 'chat_reactions.dart';
import 'chat_reply.dart';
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
    this.attach,
    this.attachMedia,
    this.attachFile,
    this.fileTooLarge,
    this.tooManyFiles,
    this.fileRefused,
    this.fileNotSent,
    this.fileUnavailable,
    this.photo,
    this.close,
    this.react,
    this.moreReactions,
    this.reactions,
    this.reactionsAll,
    this.you,
    this.tapToRemove,
    this.someone,
    this.reactionFailed,
    this.copy,
    this.copied,
    this.searchEmoji,
    this.noRecentEmoji,
    this.reply,
    this.cancelReply,
    this.messageDeleted,
    this.video,
    this.quoteUnavailable,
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
        attach: l.chatAttach,
        attachMedia: l.chatAttachMedia,
        attachFile: l.chatAttachFile,
        fileTooLarge: l.chatFileTooLarge,
        tooManyFiles: l.chatTooManyFiles,
        fileRefused: l.chatFileRefused,
        fileNotSent: l.chatFileNotSent,
        fileUnavailable: l.chatFileUnavailable,
        photo: l.chatPhoto,
        close: l.chatClose,
        react: l.chatReact,
        moreReactions: l.chatMoreReactions,
        reactions: l.chatReactions,
        reactionsAll: l.chatReactionsAll,
        you: l.chatYou,
        tapToRemove: l.chatTapToRemove,
        someone: l.chatSomeone,
        reactionFailed: l.chatReactionFailed,
        copy: l.chatCopy,
        copied: l.chatCopied,
        searchEmoji: l.chatSearchEmoji,
        noRecentEmoji: l.chatNoRecentEmoji,
        reply: l.chatReply,
        cancelReply: l.chatCancelReply,
        messageDeleted: l.chatMessageDeleted,
        video: l.chatVideo,
        quoteUnavailable: l.chatQuoteUnavailable,
      );

  final String chat, typing, connecting, empty, hint, sending, sent, seen, notSent, error, retry, call;

  /// Voice messages and buttons. Null means the SDK's translation for the app's language.
  final String? recordVoice, recording, cancelRecording, send, voiceMessage, play, pause, micDenied, voiceNotSent, voiceUnavailable;
  final String? slideToCancel, holdToRecord, pauseRecording, resumeRecording, deleteRecording;

  /// Sending and opening files. Null means the SDK's translation for the app's language.
  final String? attach, attachMedia, attachFile, fileTooLarge, tooManyFiles, fileRefused, fileNotSent, fileUnavailable, photo, close;

  /// Reactions and the message menu. Null means the SDK's translation for the app's language.
  final String? react, moreReactions, reactions, reactionsAll, you, tapToRemove, someone, reactionFailed, copy, copied, searchEmoji, noRecentEmoji;

  /// Replies (quoted messages). Null means the SDK's translation for the app's language.
  final String? reply, cancelReply, messageDeleted, video, quoteUnavailable;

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
        attach: attach ?? defaults.attach,
        attachMedia: attachMedia ?? defaults.attachMedia,
        attachFile: attachFile ?? defaults.attachFile,
        fileTooLarge: fileTooLarge ?? defaults.fileTooLarge,
        tooManyFiles: tooManyFiles ?? defaults.tooManyFiles,
        fileRefused: fileRefused ?? defaults.fileRefused,
        fileNotSent: fileNotSent ?? defaults.fileNotSent,
        fileUnavailable: fileUnavailable ?? defaults.fileUnavailable,
        photo: photo ?? defaults.photo,
        close: close ?? defaults.close,
        react: react ?? defaults.react,
        moreReactions: moreReactions ?? defaults.moreReactions,
        reactions: reactions ?? defaults.reactions,
        reactionsAll: reactionsAll ?? defaults.reactionsAll,
        you: you ?? defaults.you,
        tapToRemove: tapToRemove ?? defaults.tapToRemove,
        someone: someone ?? defaults.someone,
        reactionFailed: reactionFailed ?? defaults.reactionFailed,
        copy: copy ?? defaults.copy,
        copied: copied ?? defaults.copied,
        searchEmoji: searchEmoji ?? defaults.searchEmoji,
        noRecentEmoji: noRecentEmoji ?? defaults.noRecentEmoji,
        reply: reply ?? defaults.reply,
        cancelReply: cancelReply ?? defaults.cancelReply,
        messageDeleted: messageDeleted ?? defaults.messageDeleted,
        video: video ?? defaults.video,
        quoteUnavailable: quoteUnavailable ?? defaults.quoteUnavailable,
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
    String? attach,
    String? attachMedia,
    String? attachFile,
    String? fileTooLarge,
    String? tooManyFiles,
    String? fileRefused,
    String? fileNotSent,
    String? fileUnavailable,
    String? photo,
    String? close,
    String? react,
    String? moreReactions,
    String? reactions,
    String? reactionsAll,
    String? you,
    String? tapToRemove,
    String? someone,
    String? reactionFailed,
    String? copy,
    String? copied,
    String? searchEmoji,
    String? noRecentEmoji,
    String? reply,
    String? cancelReply,
    String? messageDeleted,
    String? video,
    String? quoteUnavailable,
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
        attach: attach ?? this.attach,
        attachMedia: attachMedia ?? this.attachMedia,
        attachFile: attachFile ?? this.attachFile,
        fileTooLarge: fileTooLarge ?? this.fileTooLarge,
        tooManyFiles: tooManyFiles ?? this.tooManyFiles,
        fileRefused: fileRefused ?? this.fileRefused,
        fileNotSent: fileNotSent ?? this.fileNotSent,
        fileUnavailable: fileUnavailable ?? this.fileUnavailable,
        photo: photo ?? this.photo,
        close: close ?? this.close,
        react: react ?? this.react,
        moreReactions: moreReactions ?? this.moreReactions,
        reactions: reactions ?? this.reactions,
        reactionsAll: reactionsAll ?? this.reactionsAll,
        you: you ?? this.you,
        tapToRemove: tapToRemove ?? this.tapToRemove,
        someone: someone ?? this.someone,
        reactionFailed: reactionFailed ?? this.reactionFailed,
        copy: copy ?? this.copy,
        copied: copied ?? this.copied,
        searchEmoji: searchEmoji ?? this.searchEmoji,
        noRecentEmoji: noRecentEmoji ?? this.noRecentEmoji,
        reply: reply ?? this.reply,
        cancelReply: cancelReply ?? this.cancelReply,
        messageDeleted: messageDeleted ?? this.messageDeleted,
        video: video ?? this.video,
        quoteUnavailable: quoteUnavailable ?? this.quoteUnavailable,
      );
}

/// A full-screen chat: an app bar (name, avatar, "typing…") over a [NexusChatView].
///
///   * `NexusChatScreen.open(context, ticket: …)` — from a server ticket
///   * `NexusChatScreen.openThread(context, chat: myChat, threadId: id)` — on a
///     [NexusChat] you already run
class NexusChatScreen extends StatefulWidget {
  const NexusChatScreen({super.key, required NexusChat this.chat, required String this.threadId, this.title, this.subtitle, this.avatarUrl, this.theme, this.strings, this.onCall, this.callIcon, this.actions, this.allowFiles = true, this.onOpenFile, this.clickableLinks = false, this.onOpenLink})
      : ticket = null,
        baseUrl = null,
        errorText = null;

  const NexusChatScreen.ticket({super.key, required Future<NexusChatTicket> Function() this.ticket, this.baseUrl, this.title, this.subtitle, this.avatarUrl, this.theme, this.strings, this.errorText, this.onCall, this.callIcon, this.actions, this.allowFiles = true, this.onOpenFile, this.clickableLinks = false, this.onOpenLink})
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

  /// See [NexusChatView.allowFiles].
  final bool allowFiles;

  /// See [NexusChatView.onOpenFile].
  final NexusChatFileOpener? onOpenFile;

  /// See [NexusChatView.clickableLinks] (off by default).
  final bool clickableLinks;

  /// See [NexusChatView.onOpenLink].
  final NexusChatLinkOpener? onOpenLink;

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
    bool allowFiles = true,
    NexusChatFileOpener? onOpenFile,
    bool clickableLinks = false,
    NexusChatLinkOpener? onOpenLink,
  }) =>
      Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => NexusChatScreen.ticket(ticket: ticket, baseUrl: baseUrl, title: title, subtitle: subtitle, avatarUrl: avatarUrl, theme: theme, strings: strings, errorText: errorText, onCall: onCall, callIcon: callIcon, actions: actions, allowFiles: allowFiles, onOpenFile: onOpenFile, clickableLinks: clickableLinks, onOpenLink: onOpenLink),
      ));

  /// Push a chat screen for a conversation of a [NexusChat] you run yourself.
  static Future<void> openThread(BuildContext context, {required NexusChat chat, required String threadId, String? title, String? subtitle, String? avatarUrl, NexusChatTheme? theme, NexusChatStrings? strings, VoidCallback? onCall, Widget? callIcon, List<Widget>? actions, bool allowFiles = true, NexusChatFileOpener? onOpenFile, bool clickableLinks = false, NexusChatLinkOpener? onOpenLink}) =>
      Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => NexusChatScreen(chat: chat, threadId: threadId, title: title, subtitle: subtitle, avatarUrl: avatarUrl, theme: theme, strings: strings, onCall: onCall, callIcon: callIcon, actions: actions, allowFiles: allowFiles, onOpenFile: onOpenFile, clickableLinks: clickableLinks, onOpenLink: onOpenLink),
      ));

  @override
  State<NexusChatScreen> createState() => _NexusChatScreenState();
}

class _NexusChatScreenState extends State<NexusChatScreen> {
  final _typing = ValueNotifier<bool>(false);
  NexusChatTicket? _first;
  late final NexusChatView _view = widget.chat != null
      ? NexusChatView(chat: widget.chat!, threadId: widget.threadId!, theme: widget.theme, strings: widget.strings, onPeerTyping: (t) => _typing.value = t, allowFiles: widget.allowFiles, onOpenFile: widget.onOpenFile, clickableLinks: widget.clickableLinks, onOpenLink: widget.onOpenLink)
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
          allowFiles: widget.allowFiles,
          onOpenFile: widget.onOpenFile,
          clickableLinks: widget.clickableLinks,
          onOpenLink: widget.onOpenLink,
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
  const NexusChatView({super.key, required NexusChat this.chat, required String this.threadId, this.theme, this.strings, this.onPeerTyping, this.allowFiles = true, this.onOpenFile, this.clickableLinks = false, this.onOpenLink})
      : ticket = null,
        baseUrl = null,
        errorText = null;

  const NexusChatView.ticket({super.key, required Future<NexusChatTicket> Function() this.ticket, this.baseUrl, this.theme, this.strings, this.errorText, this.onPeerTyping, this.allowFiles = true, this.onOpenFile, this.clickableLinks = false, this.onOpenLink})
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

  /// Show the attach button (photos, videos and documents up to 10 MB).
  /// Received files are shown either way.
  final bool allowFiles;

  /// Open a received file yourself (e.g. an in-app PDF viewer, or save/share
  /// it with `NexusChat.downloadFile`). [url] is a signed link that works for
  /// about an hour. Default: the system's browser / viewer. Pictures open in
  /// the built-in full-screen viewer and don't call this.
  final NexusChatFileOpener? onOpenFile;

  /// Make links in messages tappable (`https://…`, `www.…`, `example.com`,
  /// emails). Off by default: messages show links as plain text.
  final bool clickableLinks;

  /// Open a tapped link yourself (e.g. an in-app browser, or block some
  /// sites). Default: the browser, or the mail app for emails. Only used with
  /// [clickableLinks].
  final NexusChatLinkOpener? onOpenLink;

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
  final _inputFocus = FocusNode();

  /// What the next message replies to (shown above the message box).
  ChatEvent? _replyTo;

  /// The message flashed after jumping to it from a quote.
  String? _flashId;
  Timer? _flashTimer;

  /// Quoted messages that couldn't be found (so they aren't fetched again).
  final Set<String> _missingQuotes = {};

  /// One key per message row, to scroll to it.
  final Map<String, GlobalKey> _rowKeys = {};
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
    _inputFocus.dispose();
    _flashTimer?.cancel();
    _scroll.dispose();
    super.dispose();
  }

  void _send() {
    final text = _input.text.trim();
    final chat = _chat;
    final id = _threadId;
    if (text.isEmpty || chat == null || id == null) return;
    chat.send(id, text: text, replyTo: _replyTo?.id);
    _replyTo = null;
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
    final replyTo = _replyTo?.id;
    await chat.sendVoice(id, bytes, replyTo: replyTo);
    if (mounted && _replyTo?.id == replyTo) setState(() => _replyTo = null);
    if (_scroll.hasClients) unawaited(_scroll.animateTo(0, duration: const Duration(milliseconds: 200), curve: Curves.easeOut));
  }

  Future<void> _sendFiles(List<ChatAttachment> files) async {
    final chat = _chat;
    final id = _threadId;
    if (chat == null || id == null) return;
    // A caption typed before attaching goes with the files.
    final caption = _input.text.trim();
    final replyTo = _replyTo?.id;
    await chat.sendFiles(id, files, caption: caption.isEmpty ? null : caption, replyTo: replyTo);
    if (mounted && _replyTo?.id == replyTo) _replyTo = null;
    if (caption.isNotEmpty) {
      _input.clear();
      final resolved = _resolvedThreadId;
      if (resolved != null) chat.typing(resolved, false);
    }
    _refresh();
    if (_scroll.hasClients) unawaited(_scroll.animateTo(0, duration: const Duration(milliseconds: 200), curve: Curves.easeOut));
  }

  Future<void> _openFile(NexusChat chat, String threadId, String eventId, ChatFile f, NexusChatStrings s) async {
    try {
      final url = await chat.fileLink(threadId, eventId, f);
      if (url == null) throw StateError('file gone');
      await (widget.onOpenFile ?? openChatFileExternally)(f, url);
    } catch (e) {
      debugPrint('NexusChatView: could not open the file: $e');
      if (mounted) ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(s.fileUnavailable!)));
    }
  }

  /// A sent or received message's files: voice notes play, pictures show, the rest open.
  List<Widget> _attachments(NexusChat chat, String threadId, ChatEvent m, bool mine, _ResolvedTheme th, NexusChatStrings s) {
    if (m.deletedAt != null) return const [];
    final fg = mine ? th.onPrimary : th.text;
    final accent = mine ? th.onPrimary : th.primary;
    return [
      for (final f in m.files)
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: f.isAudio
              ? VoiceMessagePlayer(
                  key: ValueKey('voice-${m.id}-${f.id}'),
                  chat: chat,
                  threadId: threadId,
                  eventId: m.id,
                  file: f,
                  color: accent,
                  trackColor: fg.withValues(alpha: 0.25),
                  playLabel: s.play!,
                  pauseLabel: s.pause!,
                  errorText: s.voiceUnavailable!,
                )
              : f.isImage
                  ? ChatImageAttachment(
                      key: ValueKey('image-${m.id}-${f.id}'),
                      chat: chat,
                      threadId: threadId,
                      eventId: m.id,
                      file: f,
                      placeholderColor: fg.withValues(alpha: 0.08),
                      iconColor: fg.withValues(alpha: 0.6),
                      label: s.photo!,
                      errorText: s.fileUnavailable!,
                      closeLabel: s.close!,
                    )
                  : ChatFileAttachment(
                      key: ValueKey('file-${m.id}-${f.id}'),
                      file: f,
                      color: accent,
                      mutedColor: fg.withValues(alpha: 0.7),
                      open: () => _openFile(chat, threadId, m.id, f, s),
                    ),
        ),
    ];
  }

  /// How a tapped link opens — null keeps links plain text (the default).
  NexusChatLinkOpener? get _linkOpener => widget.clickableLinks ? (widget.onOpenLink ?? openChatLinkExternally) : null;

  // ── replies ───────────────────────────────────────────────────────────

  void _startReply(ChatEvent m) {
    unawaited(HapticFeedback.selectionClick());
    setState(() => _replyTo = m);
    _inputFocus.requestFocus();
  }

  ChatQuoteTexts _quoteTexts(NexusChatStrings s) => ChatQuoteTexts(
        you: s.you!,
        someone: s.someone!,
        photo: s.photo!,
        voiceMessage: s.voiceMessage!,
        video: s.video!,
        messageDeleted: s.messageDeleted!,
        unavailable: s.quoteUnavailable!,
      );

  /// The quote on top of a reply: the original (loaded, or fetched by its
  /// position); tapping it jumps there.
  Widget _quote(NexusChat chat, String threadId, String replyTo, int? seq, bool mine, _ResolvedTheme th, NexusChatStrings s) {
    final key = '$threadId/$replyTo';
    final original = chat.message(threadId, replyTo);
    final t = _quoteTexts(s);
    QuoteContent content;
    if (original != null) {
      content = quoteContentOf(original, t);
    } else if (seq != null && !_missingQuotes.contains(key)) {
      content = const QuoteContent(text: '…'); // l10n-ignore: loading ellipsis
      unawaited(chat.loadQuoted(threadId, replyTo, seq).then((e) {
        if (e == null && mounted) setState(() => _missingQuotes.add(key));
      }, onError: (_) {}));
    } else {
      content = quoteContentOf(null, t);
    }
    return ChatQuote(
      author: quoteAuthorOf(original, chat.user?.id, t),
      content: content,
      accent: mine ? th.onPrimary : th.primary,
      textColor: mine ? th.onPrimary : th.text,
      background: (mine ? th.onPrimary : th.text).withValues(alpha: mine ? 0.15 : 0.06),
      chat: chat,
      threadId: threadId,
      eventId: replyTo,
      onTap: original == null && seq == null ? null : () => _jumpTo(chat, threadId, replyTo, original?.seq ?? seq),
    );
  }

  /// Scroll to message [eventId] (loading older messages if needed) and flash it.
  Future<void> _jumpTo(NexusChat chat, String threadId, String eventId, int? seq) async {
    if (seq != null && !chat.messages(threadId).any((m) => m.id == eventId)) {
      await chat.loadUntil(threadId, seq).catchError((_) => false);
    }
    if (!mounted || !chat.messages(threadId).any((m) => m.id == eventId)) return;
    final key = _rowKeys.putIfAbsent(eventId, GlobalKey.new);
    // Rows far away aren't built yet: step towards older messages until it is.
    for (var i = 0; i < 60 && key.currentContext == null && _scroll.hasClients; i++) {
      final pos = _scroll.position;
      if (pos.pixels >= pos.maxScrollExtent) break;
      _scroll.jumpTo((pos.pixels + pos.viewportDimension * 0.8).clamp(0.0, pos.maxScrollExtent));
      await WidgetsBinding.instance.endOfFrame;
    }
    final ctx = key.currentContext;
    if (ctx == null || !ctx.mounted) return;
    await Scrollable.ensureVisible(ctx, alignment: 0.5, duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
    if (!mounted) return;
    _flashTimer?.cancel();
    setState(() => _flashId = eventId);
    _flashTimer = Timer(const Duration(milliseconds: 1200), () {
      if (mounted) setState(() => _flashId = null);
    });
  }

  ChatReactionStyle _reactionStyle(_ResolvedTheme th) => ChatReactionStyle(background: th.background, surface: th.surface, text: th.text, muted: th.mutedText, primary: th.primary);

  ChatReactionTexts _reactionTexts(NexusChatStrings s) => ChatReactionTexts(
        react: s.react!,
        moreReactions: s.moreReactions!,
        reactions: s.reactions!,
        all: s.reactionsAll!,
        you: s.you!,
        tapToRemove: s.tapToRemove!,
        someone: s.someone!,
        copy: s.copy!,
        searchEmoji: s.searchEmoji!,
        noRecentEmoji: s.noRecentEmoji!,
        close: s.close!,
        reply: s.reply!,
      );

  void _react(NexusChat chat, String threadId, String eventId, String? emoji, NexusChatStrings s) {
    unawaited(chat.react(threadId, eventId, emoji).catchError((Object e) {
      debugPrint('NexusChatView: could not react: $e');
      if (mounted) ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(s.reactionFailed!)));
    }));
  }

  /// Held a message: quick reactions above it, Copy below; + opens every emoji.
  Future<void> _openMenu(NexusChat chat, String threadId, ChatEvent m, Rect rect, Widget card, _ResolvedTheme th, NexusChatStrings s) async {
    final me = chat.user?.id;
    final current = m.reactionOf(me);
    final style = _reactionStyle(th);
    final texts = _reactionTexts(s);
    final action = await showChatMessageMenu(
      context,
      rect: rect,
      bubble: card,
      mine: m.authorKind == 'user' && m.authorId == me,
      current: current,
      canReact: me != null,
      canCopy: (m.text ?? '').isNotEmpty,
      canReply: true,
      style: style,
      texts: texts,
    );
    if (!mounted) return;
    switch (action) {
      case ChatReactAction(:final emoji):
        _react(chat, threadId, m.id, emoji, s);
      case ChatMoreReactionsAction():
        final picked = await showChatEmojiPicker(context, style: style, texts: texts);
        if (picked != null && mounted) _react(chat, threadId, m.id, picked == current ? null : picked, s);
      case ChatReplyAction():
        _startReply(m);
      case ChatCopyAction():
        await Clipboard.setData(ClipboardData(text: m.text ?? ''));
        if (mounted) ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(s.copied!), duration: const Duration(seconds: 1)));
      case null:
        break;
    }
  }

  void _showReactions(NexusChat chat, String threadId, ChatEvent m, _ResolvedTheme th, NexusChatStrings s) {
    unawaited(showChatReactionsSheet(
      context,
      reactions: m.reactions,
      me: chat.user?.id,
      style: _reactionStyle(th),
      texts: _reactionTexts(s),
      onRemoveMine: () => _react(chat, threadId, m.id, null, s),
    ));
  }

  /// A message on its way: its files by name (the bytes aren't kept).
  List<Widget> _pendingAttachments(PendingMessage p, _ResolvedTheme th) {
    final failed = p.failed;
    final fg = failed ? th.text : th.onPrimary;
    return [
      for (final f in p.files.where((f) => !f.isAudio))
        ChatFileAttachment(key: ValueKey('pending-${p.clientId}-${f.id}'), file: f, color: fg, mutedColor: fg.withValues(alpha: 0.7)),
    ];
  }

  String _pendingText(PendingMessage p, NexusChatStrings s) {
    if (p.text != null) return p.text!;
    if (p.files.isNotEmpty && p.files.any((f) => !f.isAudio)) return '';
    return '🎤 ${s.voiceMessage}';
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
                                _Bubble(theme: th, text: _pendingText(p, s), onOpenLink: _linkOpener, quote: p.replyTo == null || id == null ? null : _quote(chat, id, p.replyTo!, null, !p.failed, th, s), attachments: _pendingAttachments(p, th), mine: true, footer: p.failed ? ((p.error?.isNotEmpty ?? false) ? '${s.notSent}\n${p.error}' : s.notSent) : s.sending, failed: p.failed, onTap: p.failed ? () => chat.retry(p.clientId) : null),
                              for (final m in messages.reversed)
                                KeyedSubtree(
                                  key: _rowKeys.putIfAbsent(m.id, GlobalKey.new),
                                  // Flashes after jumping here from a quote.
                                  child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 350),
                                  color: _flashId == m.id ? th.primary.withValues(alpha: 0.16) : th.primary.withValues(alpha: 0),
                                  child: SwipeToReply(
                                  onReply: id == null || m.deletedAt != null ? null : () => _startReply(m),
                                  iconColor: th.primary,
                                  iconBackground: th.surface,
                                  child: _Bubble(
                                  key: ValueKey('msg-${m.id}'),
                                  theme: th,
                                  text: m.deletedAt != null ? '—' : (m.text ?? ''),
                                  quote: m.replyTo == null || id == null || m.deletedAt != null ? null : _quote(chat, id, m.replyTo!, m.replyToSeq, m.authorKind == 'user' && m.authorId == me, th, s),
                                  replyLabel: s.reply!,
                                  onOpenLink: _linkOpener,
                                  onReply: id == null || m.deletedAt != null ? null : () => _startReply(m),
                                  attachments: id == null ? const [] : _attachments(chat, id, m, m.authorKind == 'user' && m.authorId == me, th, s),
                                  mine: m.authorKind == 'user' && m.authorId == me,
                                  author: m.authorKind == 'user' && m.authorId == me ? null : _authorLabel(m, thread),
                                  footer: _footer(m, me, peerRead, s),
                                  reactions: m.deletedAt != null ? const [] : m.reactions,
                                  reactionStyle: _reactionStyle(th),
                                  reactionsLabel: s.reactions!,
                                  longPressHint: s.react!,
                                  onReactionsTap: id == null ? null : () => _showReactions(chat, id, m, th, s),
                                  onLongPress: id == null || m.deletedAt != null ? null : (rect, card) => _openMenu(chat, id, m, rect, card, th, s),
                                ),
                                  ),
                                  ),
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
                attach: s.attach!,
                attachMedia: s.attachMedia!,
                attachFile: s.attachFile!,
                fileTooLarge: s.fileTooLarge!,
                tooManyFiles: s.tooManyFiles!,
                fileRefused: s.fileRefused!,
                fileNotSent: s.fileNotSent!,
              ),
              onChanged: (v) {
                final rid = _resolvedThreadId;
                if (rid != null) chat?.typing(rid, v.isNotEmpty);
              },
              onSendText: _send,
              onSendVoice: _sendVoice,
              onSendFiles: widget.allowFiles ? _sendFiles : null,
              focusNode: _inputFocus,
              replyPreview: _replyTo == null || id == null
                  ? null
                  : ChatQuote(
                      key: ValueKey('reply-${_replyTo!.id}'),
                      author: quoteAuthorOf(_replyTo, me, _quoteTexts(s)),
                      content: quoteContentOf(chat?.message(id, _replyTo!.id) ?? _replyTo, _quoteTexts(s)),
                      accent: th.primary,
                      textColor: th.text,
                      background: th.surface,
                      chat: chat,
                      threadId: id,
                      eventId: _replyTo!.id,
                      maxLines: 1,
                      closeLabel: s.cancelReply!,
                      onClose: () => setState(() => _replyTo = null),
                    ),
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
  const _Bubble({
    super.key,
    required this.theme,
    required this.text,
    required this.mine,
    required this.footer,
    this.author,
    this.failed = false,
    this.onTap,
    this.attachments = const [],
    this.reactions = const [],
    this.reactionStyle,
    this.reactionsLabel = '',
    this.longPressHint,
    this.onReactionsTap,
    this.onLongPress,
    this.quote,
    this.replyLabel,
    this.onReply,
    this.onOpenLink,
  });

  final _ResolvedTheme theme;
  final String text;

  /// Shown above the text — voice messages, pictures, files.
  final List<Widget> attachments;
  final bool mine;
  final String footer;
  final String? author;
  final bool failed;
  final VoidCallback? onTap;

  /// Shown in a pill on the bubble's bottom edge.
  final List<ChatReaction> reactions;
  final ChatReactionStyle? reactionStyle;
  final String reactionsLabel;

  /// Screen readers: what a long press does ("React").
  final String? longPressHint;
  final VoidCallback? onReactionsTap;

  /// Held: the bubble's place on screen and the bubble itself (to lift it above the dimmed chat).
  final void Function(Rect rect, Widget card)? onLongPress;

  /// The message this one replies to, on top of the bubble.
  final Widget? quote;

  /// Screen readers: a "Reply" action on the message.
  final String? replyLabel;
  final VoidCallback? onReply;

  /// Tapping a link in the text; null = links stay plain text.
  final NexusChatLinkOpener? onOpenLink;

  @override
  Widget build(BuildContext context) {
    final r = Radius.circular(theme.radius);
    const small = Radius.circular(4);
    final fg = mine && !failed ? theme.onPrimary : theme.text;
    final open = onOpenLink;
    final body = open == null
        ? Text(text, style: TextStyle(fontSize: 15, color: fg))
        : ChatLinkText(text, style: TextStyle(fontSize: 15, color: fg), linkColor: mine && !failed ? theme.onPrimary : theme.primary, onOpen: open);
    // Plain text: holding a message opens its menu (Copy is there).
    final card = Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      decoration: BoxDecoration(
        color: mine ? (failed ? theme.surface : theme.primary) : theme.surface,
        borderRadius: BorderRadiusDirectional.only(topStart: r, topEnd: r, bottomStart: mine ? r : small, bottomEnd: mine ? small : r),
      ),
      child: attachments.isEmpty && quote == null
          ? body
          : Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (quote != null) Padding(padding: const EdgeInsets.only(bottom: 6), child: quote!),
                ...attachments,
                if (text.isNotEmpty) body,
              ],
            ),
    );
    final held = onLongPress;
    final hasReactions = reactions.isNotEmpty && reactionStyle != null;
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
              // The pill overlaps the bubble's bottom edge; the room below it is INSIDE the
              // stack so the pill can be tapped (hits outside a stack's size are ignored).
              Stack(
                children: [
                  Padding(
                    padding: EdgeInsets.only(bottom: hasReactions ? 18 : 0),
                    child: Builder(
                      builder: (cardContext) => Semantics(
                        onLongPressHint: held == null ? null : longPressHint,
                        customSemanticsActions: onReply == null || replyLabel == null ? null : {CustomSemanticsAction(label: replyLabel!): onReply!},
                        child: GestureDetector(
                          onLongPress: held == null
                              ? null
                              : () {
                                  final box = cardContext.findRenderObject() as RenderBox?;
                                  if (box == null || !box.hasSize) return;
                                  held(box.localToGlobal(Offset.zero) & box.size, card);
                                },
                          child: card,
                        ),
                      ),
                    ),
                  ),
                  if (hasReactions)
                    PositionedDirectional(
                      bottom: 0,
                      start: mine ? null : 10,
                      end: mine ? 10 : null,
                      child: ChatReactionPill(reactions: reactions, style: reactionStyle!, label: reactionsLabel, onTap: onReactionsTap),
                    ),
                ],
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
