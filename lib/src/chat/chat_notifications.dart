/// Live Chat message notifications on the phone.
///
/// Live Chat sends one when a message arrives for someone who isn't looking at
/// that conversation (see the backend's LiveChatPush). This file:
///
///   * shows it on Android (data message → one notification per conversation,
///     in a "Messages" channel); iOS shows the alert itself
///   * removes it when the conversation is read — here or on another phone
///   * remembers which conversation is on screen, so its messages don't notify
///   * hands the phone's push token to [NexusChat] so it can link this phone
///   * routes a tap to the app ([NexusChatOpen]) — queued until the app listens,
///     so the tap that cold-started the app isn't lost
library;

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show visibleForTesting;

import '../../nexus_platform_interface.dart';
import '../l10n.dart';
import '../logging.dart';

/// A tapped message notification: open this conversation.
class NexusChatOpen {
  NexusChatOpen._(this.data);

  /// The whole notification payload.
  final Map<String, dynamic> data;

  /// The conversation (`lct_…`).
  String get threadId => data['thread_id'] as String? ?? '';

  /// `support` (with your team), `direct` or `group`.
  String get kind => data['kind'] as String? ?? '';

  /// Your own id for the conversation, when your server set one (e.g. `order:91`).
  String? get externalRef => data['external_ref'] as String?;

  /// The message that was notified.
  String? get eventId => data['event_id'] as String?;

  bool get isSupport => kind == 'support';
}

/// The phone's push registration, as Live Chat needs it.
typedef ChatPushTarget = ({String token, String platform, String provider});

abstract final class ChatNotifications {
  static const messageType = 'livechat_message';
  static const readType = 'livechat_read';
  static const _channelId = 'nexus_chat';

  static bool isChat(Map<String, dynamic> data) {
    final t = data['type'];
    return t == messageType || t == readType;
  }

  /// A stable Android notification id per conversation (the same in the
  /// background isolate that posts it and the app that removes it).
  static int notificationId(String threadId) {
    var h = 0x811c9dc5;
    for (final c in threadId.codeUnits) {
      h = ((h ^ c) * 0x01000193) & 0x7fffffff;
    }
    return h;
  }

  static String collapseKey(String threadId) => 'lc_$threadId';

  // ── the phone's push token (set by Push) ────────────────────────────────

  static ChatPushTarget? _target;
  static final _targetChanges = StreamController<ChatPushTarget>.broadcast();

  static ChatPushTarget? get pushTarget => _target;
  static Stream<ChatPushTarget> get pushTargetChanges => _targetChanges.stream;

  /// Called by Push whenever it registers a token.
  static void setPushTarget(ChatPushTarget t) {
    if (_target == t) return;
    _target = t;
    _targetChanges.add(t);
  }

  // ── what is on screen ───────────────────────────────────────────────────

  static String? _viewing;

  /// The conversation the chat screen shows right now (null: none, or the app is in the background).
  static String? get viewing => _viewing;

  static void setViewing(String? threadId) {
    _viewing = threadId;
    if (threadId != null) unawaited(dismiss(threadId));
  }

  // ── showing / removing ──────────────────────────────────────────────────

  /// A chat push arrived (any app state). Android posts or removes the
  /// notification; iOS has shown the alert already, so only a read matters.
  static Future<void> handle(Map<String, dynamic> data, {required bool android}) async {
    final threadId = data['thread_id'] as String?;
    if (threadId == null || threadId.isEmpty) return;
    if (data['type'] == readType) {
      await dismiss(threadId);
      return;
    }
    if (!android || _viewing == threadId) return;
    try {
      await NexusPlatform.instance.showNotification(
        id: notificationId(threadId),
        title: data['title'] as String?,
        body: data['body'] as String?,
        channelId: _channelId,
        channelName: NexusText.current.chatNotificationChannel,
        payload: jsonEncode(data),
      );
    } catch (e) {
      NexusLog.warn('chat: could not show the notification: $e');
    }
  }

  /// Remove the conversation's notification (Android by id; iOS by the
  /// payload's `cid`, which Live Chat sets to the conversation's key).
  static Future<void> dismiss(String threadId) async {
    try {
      await NexusPlatform.instance.pushAuthDismiss(id: notificationId(threadId), cid: collapseKey(threadId));
    } catch (_) {}
  }

  // ── taps ────────────────────────────────────────────────────────────────

  static void Function(NexusChatOpen open)? _onOpen;
  static final List<NexusChatOpen> _pending = [];

  /// Where a tapped message notification goes. Opens that happened before it
  /// was set (the one that launched the app) are delivered as soon as it is.
  static set onOpen(void Function(NexusChatOpen open)? handler) {
    _onOpen = handler;
    if (handler == null) return;
    final queued = List.of(_pending);
    _pending.clear();
    for (final o in queued) {
      handler(o);
    }
  }

  static void Function(NexusChatOpen open)? get onOpen => _onOpen;

  @visibleForTesting
  static void resetForTest() {
    _onOpen = null;
    _pending.clear();
    _viewing = null;
    _target = null;
  }

  /// A message notification was tapped.
  static void opened(Map<String, dynamic> data) {
    final open = NexusChatOpen._(Map.of(data));
    if (open.threadId.isEmpty) return;
    unawaited(dismiss(open.threadId));
    final h = _onOpen;
    if (h == null) {
      _pending.add(open);
    } else {
      h(open);
    }
  }
}
