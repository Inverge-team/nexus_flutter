/// Replies in the ready-made chat UI, the way people know them from their
/// messenger:
///
///   * **swipe** a message towards the end of the line (right; left in
///     Arabic/Kurdish/Persian) — a reply arrow follows the finger, a tick of
///     vibration says "far enough", letting go replies — or choose **Reply**
///     after holding the message
///   * the message box shows what you reply to (name, text or 📷/🎤/file, a
///     thumbnail for pictures) with **×** to cancel
///   * the sent message carries the quote on top; **tapping** it jumps to the
///     original and flashes it
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';

import 'chat_client.dart';
import 'chat_models.dart';

/// What a quote shows for a message: an icon (picture, voice…), the text, and
/// the picture to thumbnail.
class QuoteContent {
  const QuoteContent({required this.text, this.icon, this.image, this.italic = false});
  final String text;
  final IconData? icon;
  final ChatFile? image;
  final bool italic;
}

/// The quote texts (already translated).
class ChatQuoteTexts {
  const ChatQuoteTexts({required this.you, required this.someone, required this.photo, required this.voiceMessage, required this.video, required this.messageDeleted, required this.unavailable});
  final String you, someone, photo, voiceMessage, video, messageDeleted, unavailable;
}

/// A quote's text for [m] (null = not available).
QuoteContent quoteContentOf(ChatEvent? m, ChatQuoteTexts t) {
  if (m == null) return QuoteContent(text: t.unavailable, italic: true);
  if (m.deletedAt != null) return QuoteContent(text: t.messageDeleted, icon: Iconsax.forbidden_copy, italic: true);
  final text = (m.text ?? '').replaceAll(RegExp(r'\s+'), ' ').trim();
  final files = m.files;
  final image = files.where((f) => f.isImage).firstOrNull;
  if (image != null) return QuoteContent(text: text.isNotEmpty ? text : t.photo, icon: Iconsax.camera_copy, image: image);
  final audio = files.where((f) => f.isAudio).firstOrNull;
  if (audio != null) return QuoteContent(text: text.isNotEmpty ? text : t.voiceMessage, icon: Iconsax.microphone_2_copy);
  final video = files.where((f) => f.isVideo).firstOrNull;
  if (video != null) return QuoteContent(text: text.isNotEmpty ? text : t.video, icon: Iconsax.video_copy);
  final other = files.firstOrNull;
  if (other != null) return QuoteContent(text: text.isNotEmpty ? text : other.name, icon: Iconsax.document_text_copy);
  return QuoteContent(text: text);
}

/// Who wrote the quoted message: "You", their name, or "Someone".
String quoteAuthorOf(ChatEvent? m, String? me, ChatQuoteTexts t) {
  if (m == null) return t.someone;
  if (m.authorKind == 'user' && m.authorId != null && m.authorId == me) return t.you;
  final n = m.authorName?.trim();
  return (n == null || n.isEmpty) ? t.someone : n;
}

/// The quote block: a coloured bar on the start side, the author in
/// [accent], one or two lines of [content], a thumbnail at the end; with
/// [onClose] an × (the message box's reply preview).
class ChatQuote extends StatelessWidget {
  const ChatQuote({
    super.key,
    required this.author,
    required this.content,
    required this.accent,
    required this.textColor,
    required this.background,
    this.chat,
    this.threadId,
    this.eventId,
    this.onTap,
    this.onClose,
    this.closeLabel,
    this.maxLines = 2,
  });

  final String author;
  final QuoteContent content;
  final Color accent;
  final Color textColor;
  final Color background;

  /// For the picture thumbnail's signed link.
  final NexusChat? chat;
  final String? threadId;
  final String? eventId;
  final VoidCallback? onTap;
  final VoidCallback? onClose;
  final String? closeLabel;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    final image = content.image;
    return Material(
      color: background,
      borderRadius: BorderRadius.circular(8),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(width: 4, color: accent),
              Expanded(
                child: Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(8, 6, 8, 6),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(author, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: accent)),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          if (content.icon != null) ...[
                            Icon(content.icon, size: 14, color: textColor.withValues(alpha: 0.7)),
                            const SizedBox(width: 4),
                          ],
                          Flexible(
                            child: Text(
                              content.text,
                              maxLines: maxLines,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 13, color: textColor.withValues(alpha: 0.8), fontStyle: content.italic ? FontStyle.italic : null),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              if (image != null && chat != null && threadId != null && eventId != null) _Thumb(chat: chat!, threadId: threadId!, eventId: eventId!, file: image),
              if (onClose != null)
                Center(
                  child: IconButton(
                    tooltip: closeLabel,
                    visualDensity: VisualDensity.compact,
                    onPressed: onClose,
                    icon: Icon(Iconsax.close_circle_copy, size: 20, color: textColor.withValues(alpha: 0.6)),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Thumb extends StatefulWidget {
  const _Thumb({required this.chat, required this.threadId, required this.eventId, required this.file});
  final NexusChat chat;
  final String threadId;
  final String eventId;
  final ChatFile file;

  @override
  State<_Thumb> createState() => _ThumbState();
}

class _ThumbState extends State<_Thumb> {
  String? _url;

  @override
  void initState() {
    super.initState();
    unawaited(widget.chat.fileLink(widget.threadId, widget.eventId, widget.file).then((u) {
      if (mounted) setState(() => _url = u);
    }, onError: (_) {}));
  }

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 52,
        child: _url == null ? const SizedBox.shrink() : Image.network(_url!, fit: BoxFit.cover, errorBuilder: (_, _, _) => const SizedBox.shrink()),
      );
}

/// Swipe a message towards the end of the line to reply. The message follows
/// the finger (with resistance past the reply point), a reply arrow fades in
/// behind it, and a light vibration marks the point; letting go beyond it replies.
class SwipeToReply extends StatefulWidget {
  const SwipeToReply({super.key, required this.child, required this.onReply, required this.iconColor, required this.iconBackground});

  final Widget child;
  final VoidCallback? onReply;
  final Color iconColor;
  final Color iconBackground;

  /// How far to swipe (logical pixels) to reply.
  static const threshold = 64.0;

  @override
  State<SwipeToReply> createState() => _SwipeToReplyState();
}

class _SwipeToReplyState extends State<SwipeToReply> with SingleTickerProviderStateMixin {
  late final AnimationController _back = AnimationController(vsync: this, duration: const Duration(milliseconds: 180))..addListener(() => setState(() => _offset = _from * (1 - _back.value)));
  double _offset = 0;
  double _from = 0;
  bool _armed = false;

  @override
  void dispose() {
    _back.dispose();
    super.dispose();
  }

  bool get _rtl => Directionality.of(context) == TextDirection.rtl;

  void _update(DragUpdateDetails d) {
    // Only towards the end of the line.
    final dx = _rtl ? -d.delta.dx : d.delta.dx;
    final raw = (_offset / _resist(_offset) + dx).clamp(0.0, 200.0);
    setState(() => _offset = raw * _resist(raw));
    final armed = _offset >= SwipeToReply.threshold;
    if (armed && !_armed) unawaited(HapticFeedback.lightImpact());
    _armed = armed;
  }

  /// Follows the finger 1:1 up to the threshold, then at a third of the pace.
  static double _resist(double raw) => raw <= SwipeToReply.threshold || raw == 0 ? 1 : (SwipeToReply.threshold + (raw - SwipeToReply.threshold) * 0.3) / raw;

  void _end([DragEndDetails? _]) {
    if (_armed) widget.onReply?.call();
    _armed = false;
    _from = _offset;
    unawaited(_back.forward(from: 0));
  }

  @override
  Widget build(BuildContext context) {
    if (widget.onReply == null) return widget.child;
    final progress = (_offset / SwipeToReply.threshold).clamp(0.0, 1.0);
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onHorizontalDragStart: (_) => _back.stop(),
      onHorizontalDragUpdate: _update,
      onHorizontalDragEnd: _end,
      onHorizontalDragCancel: _end,
      child: Stack(
        alignment: AlignmentDirectional.centerStart,
        children: [
          if (_offset > 0)
            PositionedDirectional(
              start: 4,
              child: Opacity(
                opacity: progress,
                child: Transform.scale(
                  scale: 0.6 + 0.4 * progress,
                  child: Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(color: widget.iconBackground, shape: BoxShape.circle),
                    alignment: Alignment.center,
                    child: Transform.flip(flipX: _rtl, child: Icon(Iconsax.undo_copy, size: 18, color: widget.iconColor)),
                  ),
                ),
              ),
            ),
          Transform.translate(offset: Offset(_rtl ? -_offset : _offset, 0), child: widget.child),
        ],
      ),
    );
  }
}
