/// Message reactions in the ready-made chat UI, the way people know them from
/// their messenger:
///
///   * **hold** a message → the screen dims, the message lifts, a bar of quick
///     reactions pops up above it (and a menu with Copy below); **+** opens
///     every emoji (search, recents, skin tones)
///   * your current reaction is highlighted — tapping it again takes it back
///   * reactions sit in a small pill on the bubble's bottom edge (up to three
///     emoji + how many); **tap** it to see who reacted, and remove yours
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:emoji_picker_flutter/emoji_picker_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';

import 'chat_models.dart';

/// The quick reactions shown when a message is held.
const chatQuickReactions = ['👍', '❤️', '😂', '😮', '😢', '🙏'];

/// Colours the reaction UI draws with (from the chat theme).
class ChatReactionStyle {
  const ChatReactionStyle({required this.background, required this.surface, required this.text, required this.muted, required this.primary});
  final Color background, surface, text, muted, primary;
}

/// The reaction UI's texts (already translated).
class ChatReactionTexts {
  const ChatReactionTexts({
    required this.react,
    required this.moreReactions,
    required this.reactions,
    required this.all,
    required this.you,
    required this.tapToRemove,
    required this.someone,
    required this.copy,
    required this.searchEmoji,
    required this.noRecentEmoji,
    required this.close,
    this.reply = '',
  });

  /// The menu's Reply row (shown when the menu is opened with `canReply`).
  final String reply;
  final String react, moreReactions, reactions, all, you, tapToRemove, someone, copy, searchEmoji, noRecentEmoji, close;
}

/// Distinct emoji of [reactions], most used first (ties: who reacted first).
List<MapEntry<String, int>> groupReactions(List<ChatReaction> reactions) {
  final counts = <String, int>{};
  for (final r in reactions) {
    counts[r.emoji] = (counts[r.emoji] ?? 0) + 1;
  }
  final order = counts.keys.toList();
  final entries = [for (final e in order) MapEntry(e, counts[e]!)];
  entries.sort((a, b) => b.value != a.value ? b.value.compareTo(a.value) : order.indexOf(a.key).compareTo(order.indexOf(b.key)));
  return entries;
}

/// The pill on a bubble's bottom edge: up to three emoji and the total.
class ChatReactionPill extends StatelessWidget {
  const ChatReactionPill({super.key, required this.reactions, required this.style, required this.label, this.onTap});

  final List<ChatReaction> reactions;
  final ChatReactionStyle style;

  /// For screen readers ("Reactions").
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final groups = groupReactions(reactions);
    final total = reactions.length;
    return Semantics(
      button: onTap != null,
      label: '$label: ${groups.map((g) => '${g.key} ${g.value}').join(', ')}',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          decoration: BoxDecoration(
            color: style.surface,
            borderRadius: BorderRadius.circular(14),
            // The ring in the page colour makes the pill sit ON the bubble's edge.
            border: Border.all(color: style.background, width: 2),
            boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.08), blurRadius: 3, offset: const Offset(0, 1))],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final g in groups.take(3)) Text(g.key, style: const TextStyle(fontSize: 14, height: 1.2)),
              if (total > 1) ...[
                const SizedBox(width: 3),
                Text('$total', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: style.muted)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// What the held-message overlay should do.
sealed class ChatMessageAction {
  const ChatMessageAction();
}

class ChatReactAction extends ChatMessageAction {
  const ChatReactAction(this.emoji);

  /// Null = take my reaction back.
  final String? emoji;
}

class ChatMoreReactionsAction extends ChatMessageAction {
  const ChatMoreReactionsAction();
}

class ChatCopyAction extends ChatMessageAction {
  const ChatCopyAction();
}

class ChatReplyAction extends ChatMessageAction {
  const ChatReplyAction();
}

/// Hold-a-message overlay: dims the chat, lifts [bubble] (drawn at [rect],
/// the held bubble's place on screen), quick reactions above, a menu below.
/// Resolves to what the user picked, or null.
Future<ChatMessageAction?> showChatMessageMenu(
  BuildContext context, {
  required Rect rect,
  required Widget bubble,
  required bool mine,
  required String? current,
  required bool canReact,
  required bool canCopy,
  bool canReply = false,
  required ChatReactionStyle style,
  required ChatReactionTexts texts,
}) {
  unawaited(HapticFeedback.mediumImpact());
  return Navigator.of(context).push(PageRouteBuilder<ChatMessageAction>(
    opaque: false,
    barrierDismissible: true,
    barrierLabel: texts.close,
    barrierColor: Colors.black.withValues(alpha: 0.35),
    transitionDuration: const Duration(milliseconds: 220),
    reverseTransitionDuration: const Duration(milliseconds: 150),
    pageBuilder: (ctx, anim, _) => _MessageMenu(
      animation: anim,
      rect: rect,
      bubble: bubble,
      mine: mine,
      current: current,
      canReact: canReact,
      canCopy: canCopy,
      canReply: canReply,
      style: style,
      texts: texts,
    ),
  ));
}

class _MessageMenu extends StatelessWidget {
  const _MessageMenu({
    required this.animation,
    required this.rect,
    required this.bubble,
    required this.mine,
    required this.current,
    required this.canReact,
    required this.canCopy,
    this.canReply = false,
    required this.style,
    required this.texts,
  });

  final Animation<double> animation;
  final bool canReply;
  final Rect rect;
  final Widget bubble;
  final bool mine;
  final String? current;
  final bool canReact;
  final bool canCopy;
  final ChatReactionStyle style;
  final ChatReactionTexts texts;

  static const _barHeight = 52.0;
  static const _item = 42.0;
  static const _gap = 8.0;
  static const _menuRow = 48.0;

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final screen = mq.size;
    final top = mq.padding.top + 8;
    final bottom = screen.height - mq.padding.bottom - 8;
    final rows = (canReply ? 1 : 0) + (canCopy ? 1 : 0);
    final hasMenu = rows > 0;
    final menuHeight = hasMenu ? _menuRow * rows + 8 : 0.0;
    final barHeight = canReact ? _barHeight + _gap : 0.0;

    // Lift the bubble so the bar fits above it and the menu below (like a messenger does).
    final minTop = top + barHeight;
    final maxTop = bottom - menuHeight - (hasMenu ? _gap : 0) - rect.height;
    final bubbleTop = maxTop < minTop ? minTop : rect.top.clamp(minTop, maxTop);
    final barWidth = math.min(screen.width - 16, (chatQuickReactions.length + 1) * _item + 16);
    // Line the bar and the menu up with the bubble's outer edge (right or left — RTL included).
    final atRight = rect.center.dx > screen.width / 2;
    final side = atRight ? rect.right - barWidth : rect.left;
    final barLeft = side.clamp(8.0, screen.width - barWidth - 8);
    final menuWidth = math.min(220.0, screen.width - 16);
    final menuLeft = (atRight ? rect.right - menuWidth : rect.left).clamp(8.0, screen.width - menuWidth - 8);
    final menuTop = math.min(bubbleTop + rect.height + _gap, bottom - menuHeight);

    final curve = CurvedAnimation(parent: animation, curve: Curves.easeOutBack, reverseCurve: Curves.easeIn);
    return Stack(
      children: [
        // The held message, lifted above the dimmed chat.
        AnimatedBuilder(
          animation: animation,
          builder: (_, child) => Positioned(
            left: rect.left,
            width: rect.width,
            top: rect.top + (bubbleTop - rect.top) * Curves.easeOut.transform(animation.value),
            child: child!,
          ),
          child: IgnorePointer(child: Material(type: MaterialType.transparency, child: bubble)),
        ),
        if (canReact)
          Positioned(
            left: barLeft,
            top: bubbleTop - _barHeight - _gap,
            width: barWidth,
            height: _barHeight,
            child: ScaleTransition(
              scale: curve,
              alignment: atRight ? Alignment.bottomRight : Alignment.bottomLeft,
              child: FadeTransition(opacity: animation, child: _bar(context)),
            ),
          ),
        if (hasMenu)
          Positioned(
            left: menuLeft,
            top: menuTop,
            width: menuWidth,
            child: FadeTransition(
              opacity: animation,
              child: ScaleTransition(
                scale: Tween(begin: 0.9, end: 1.0).animate(curve),
                alignment: atRight ? Alignment.topRight : Alignment.topLeft,
                child: _menu(context),
              ),
            ),
          ),
      ],
    );
  }

  Widget _bar(BuildContext context) => Material(
        color: style.surface,
        elevation: 6,
        shadowColor: Colors.black38,
        borderRadius: BorderRadius.circular(_barHeight / 2),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (var i = 0; i < chatQuickReactions.length; i++)
                _Staggered(
                  animation: animation,
                  index: i,
                  child: _EmojiButton(
                    emoji: chatQuickReactions[i],
                    selected: current == chatQuickReactions[i],
                    style: style,
                    onTap: () {
                      unawaited(HapticFeedback.selectionClick());
                      // Tapping my own reaction takes it back.
                      Navigator.of(context).pop(ChatReactAction(current == chatQuickReactions[i] ? null : chatQuickReactions[i]));
                    },
                  ),
                ),
              _Staggered(
                animation: animation,
                index: chatQuickReactions.length,
                child: SizedBox(
                  width: _item,
                  height: _item,
                  child: current != null && !chatQuickReactions.contains(current)
                      // My reaction isn't a quick one: show it (selected) in place of +, tap = take back.
                      ? _EmojiButton(emoji: current!, selected: true, style: style, onTap: () => Navigator.of(context).pop(const ChatReactAction(null)))
                      : IconButton(
                          tooltip: texts.moreReactions,
                          padding: EdgeInsets.zero,
                          style: IconButton.styleFrom(backgroundColor: style.muted.withValues(alpha: 0.15)),
                          onPressed: () => Navigator.of(context).pop(const ChatMoreReactionsAction()),
                          icon: Icon(Iconsax.add_copy, size: 20, color: style.muted),
                        ),
                ),
              ),
            ],
          ),
        ),
      );

  Widget _menu(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    Widget row(String label, Widget icon, ChatMessageAction action) => InkWell(
          onTap: () => Navigator.of(context).pop(action),
          child: SizedBox(
            height: _menuRow,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  Expanded(child: Text(label, style: TextStyle(fontSize: 15, color: style.text))),
                  icon,
                ],
              ),
            ),
          ),
        );
    return Material(
      color: style.surface,
      elevation: 6,
      shadowColor: Colors.black38,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (canReply) row(texts.reply, Transform.flip(flipX: rtl, child: Icon(Iconsax.undo_copy, size: 20, color: style.muted)), const ChatReplyAction()),
          if (canReply && canCopy) Divider(height: 1, thickness: 0.5, color: style.muted.withValues(alpha: 0.25)),
          if (canCopy) row(texts.copy, Icon(Iconsax.copy_copy, size: 20, color: style.muted), const ChatCopyAction()),
        ],
      ),
    );
  }
}

/// Pops the quick reactions in one after another.
class _Staggered extends StatelessWidget {
  const _Staggered({required this.animation, required this.index, required this.child});
  final Animation<double> animation;
  final int index;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final start = (index * 0.06).clamp(0.0, 0.5);
    return ScaleTransition(
      scale: CurvedAnimation(parent: animation, curve: Interval(start, math.min(1.0, start + 0.6), curve: Curves.easeOutBack)),
      child: child,
    );
  }
}

class _EmojiButton extends StatelessWidget {
  const _EmojiButton({required this.emoji, required this.selected, required this.style, required this.onTap});
  final String emoji;
  final bool selected;
  final ChatReactionStyle style;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        selected: selected,
        label: emoji,
        child: InkResponse(
          onTap: onTap,
          radius: 24,
          child: Container(
            width: _MessageMenu._item,
            height: _MessageMenu._item,
            alignment: Alignment.center,
            decoration: BoxDecoration(shape: BoxShape.circle, color: selected ? style.muted.withValues(alpha: 0.22) : null),
            child: Text(emoji, style: const TextStyle(fontSize: 26, height: 1.15)),
          ),
        ),
      );
}

/// Every emoji (search, recents, skin tones) in a bottom sheet. The pick, or null.
Future<String?> showChatEmojiPicker(BuildContext context, {required ChatReactionStyle style, required ChatReactionTexts texts}) {
  final height = MediaQuery.sizeOf(context).height * 0.5;
  return showModalBottomSheet<String>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    backgroundColor: style.background,
    showDragHandle: true,
    builder: (ctx) => SizedBox(
      height: height,
      child: EmojiPicker(
        onEmojiSelected: (_, emoji) => Navigator.of(ctx).pop(emoji.emoji),
        config: Config(
          height: height,
          locale: Localizations.maybeLocaleOf(ctx) ?? const Locale('en'),
          emojiViewConfig: EmojiViewConfig(
            columns: 8,
            emojiSizeMax: 30,
            backgroundColor: style.background,
            noRecents: Text(texts.noRecentEmoji, style: TextStyle(fontSize: 15, color: style.muted)),
          ),
          categoryViewConfig: CategoryViewConfig(
            backgroundColor: style.background,
            indicatorColor: style.primary,
            iconColor: style.muted,
            iconColorSelected: style.primary,
            backspaceColor: style.primary,
          ),
          skinToneConfig: SkinToneConfig(dialogBackgroundColor: style.surface, indicatorColor: style.muted),
          bottomActionBarConfig: BottomActionBarConfig(
            showBackspaceButton: false,
            backgroundColor: style.background,
            buttonColor: style.background,
            buttonIconColor: style.muted,
          ),
          searchViewConfig: SearchViewConfig(backgroundColor: style.background, buttonIconColor: style.muted, hintText: texts.searchEmoji),
        ),
      ),
    ),
  );
}

/// Who reacted: tabs (All · each emoji with its count) and a row per person;
/// tapping your own row takes your reaction back.
Future<void> showChatReactionsSheet(
  BuildContext context, {
  required List<ChatReaction> reactions,
  required String? me,
  required ChatReactionStyle style,
  required ChatReactionTexts texts,
  required VoidCallback onRemoveMine,
}) =>
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: style.background,
      showDragHandle: true,
      builder: (_) => _ReactionsSheet(reactions: reactions, me: me, style: style, texts: texts, onRemoveMine: onRemoveMine),
    );

class _ReactionsSheet extends StatefulWidget {
  const _ReactionsSheet({required this.reactions, required this.me, required this.style, required this.texts, required this.onRemoveMine});
  final List<ChatReaction> reactions;
  final String? me;
  final ChatReactionStyle style;
  final ChatReactionTexts texts;
  final VoidCallback onRemoveMine;

  @override
  State<_ReactionsSheet> createState() => _ReactionsSheetState();
}

class _ReactionsSheetState extends State<_ReactionsSheet> {
  String? _tab; // null = All

  @override
  Widget build(BuildContext context) {
    final st = widget.style;
    final t = widget.texts;
    final groups = groupReactions(widget.reactions);
    // Mine first, then newest first.
    final rows = widget.reactions.where((r) => _tab == null || r.emoji == _tab).toList()
      ..sort((a, b) {
        if (a.isBy(widget.me) != b.isBy(widget.me)) return a.isBy(widget.me) ? -1 : 1;
        return (b.at ?? DateTime(0)).compareTo(a.at ?? DateTime(0));
      });
    Widget tab(String? key, String label) {
      final on = _tab == key;
      return Padding(
        padding: const EdgeInsetsDirectional.only(end: 6),
        child: ChoiceChip(
          label: Text(label),
          selected: on,
          showCheckmark: false,
          onSelected: (_) => setState(() => _tab = key),
          selectedColor: st.primary.withValues(alpha: 0.15),
          backgroundColor: st.surface,
          side: BorderSide(color: on ? st.primary : Colors.transparent),
          labelStyle: TextStyle(color: on ? st.primary : st.text, fontWeight: on ? FontWeight.w600 : FontWeight.normal),
        ),
      );
    }

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(20, 0, 20, 8),
            child: Text(t.reactions, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: st.text)),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(children: [
              tab(null, '${t.all} ${widget.reactions.length}'),
              for (final g in groups) tab(g.key, '${g.key} ${g.value}'),
            ]),
          ),
          const SizedBox(height: 4),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.only(bottom: 16),
              children: [
                for (final r in rows)
                  Builder(builder: (ctx) {
                    final mine = r.isBy(widget.me);
                    final name = mine ? t.you : ((r.authorName?.trim().isNotEmpty ?? false) ? r.authorName!.trim() : t.someone);
                    return ListTile(
                      onTap: mine
                          ? () {
                              Navigator.of(ctx).pop();
                              widget.onRemoveMine();
                            }
                          : null,
                      leading: CircleAvatar(
                        backgroundColor: st.surface,
                        child: Text(name.characters.first.toUpperCase(), style: TextStyle(color: st.text)),
                      ),
                      title: Text(name, style: TextStyle(color: st.text, fontWeight: FontWeight.w500)),
                      subtitle: mine ? Text(t.tapToRemove, style: TextStyle(color: st.muted, fontSize: 12)) : null,
                      trailing: Text(r.emoji, style: const TextStyle(fontSize: 24)),
                    );
                  }),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
