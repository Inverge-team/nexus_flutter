/// Links in chat text — the same rule as the website widget and the Agents
/// Workspace (JS SDK `src/chat/links.ts`, console `src/lib/chat-links.ts`;
/// keep them in step — same test cases).
///
/// Found: `https://…` / `http://…`, `www.…`, bare domains (`inverge.net/help`)
/// and email addresses. Links only ever become `https:`/`http:`/`mailto:` —
/// never `javascript:` or any other scheme — and never carry credentials.
/// Trailing punctuation (`.`, `,`, `)`…) stays text.
library;

import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

/// A run of chat text: plain, or a link with its safe [href].
class ChatTextPart {
  const ChatTextPart(this.text, [this.href]);
  final String text;
  final Uri? href;
  bool get isLink => href != null;
}

/// Opens a link tapped in a message.
typedef NexusChatLinkOpener = Future<void> Function(Uri uri);

const _tld = '(?:com|net|org|io|co|app|dev|ai|me|info|biz|edu|gov|shop|store|online|site|tech|xyz|news|blog|page|link|live|cloud|digital|[a-z]{2})';
const _email = r'[a-z0-9._%+-]+@(?:[a-z0-9-]+\.)+[a-z]{2,24}';
const _url = r'''(?:https?:\/\/|www\.)[^\s<>"']+''';
const _bare = '(?<![@\\w.-])(?:[a-z0-9](?:[a-z0-9-]*[a-z0-9])?\\.)+$_tld(?::\\d{2,5})?(?:\\/[^\\s<>"\']*)?(?![\\w@-])';
final _find = RegExp('($_email)|($_url|$_bare)', caseSensitive: false, unicode: true);

/// Split [text] into plain runs and links.
List<ChatTextPart> chatLinkParts(String text) {
  final out = <ChatTextPart>[];
  var last = 0;
  for (final m in _find.allMatches(text)) {
    if (m.start < last) continue;
    var raw = m[0]!;
    // A sentence's closing punctuation isn't part of the link; a ")" only when it doesn't close one opened inside.
    while (raw.isNotEmpty) {
      final end = raw[raw.length - 1];
      if (r'''.,;:!?'"'''.contains(end)) {
        raw = raw.substring(0, raw.length - 1);
      } else if (end == ')' && '('.allMatches(raw).length < ')'.allMatches(raw).length) {
        raw = raw.substring(0, raw.length - 1);
      } else if (end == ']' && '['.allMatches(raw).length < ']'.allMatches(raw).length) {
        raw = raw.substring(0, raw.length - 1);
      } else {
        break;
      }
    }
    final href = raw.isEmpty ? null : _hrefOf(raw, m[1] != null);
    if (href == null) continue;
    if (m.start > last) out.add(ChatTextPart(text.substring(last, m.start)));
    out.add(ChatTextPart(raw, href));
    last = m.start + raw.length;
  }
  if (last < text.length) out.add(ChatTextPart(text.substring(last)));
  return out;
}

Uri? _hrefOf(String raw, bool email) {
  final candidate = email ? 'mailto:$raw' : (RegExp(r'^https?://', caseSensitive: false).hasMatch(raw) ? raw : 'https://$raw');
  final u = Uri.tryParse(candidate);
  if (u == null) return null;
  final scheme = u.scheme.toLowerCase();
  if (scheme == 'mailto') return email ? u : null;
  if (scheme != 'https' && scheme != 'http') return null;
  if (u.userInfo.isNotEmpty || !u.host.contains('.')) return null;
  return u;
}

/// The default way to open a link: the browser (or the mail app for emails).
Future<void> openChatLinkExternally(Uri uri) async {
  await launchUrl(uri, mode: uri.scheme == 'mailto' ? LaunchMode.platformDefault : LaunchMode.externalApplication);
}

/// Message text with tappable links (underlined, in [linkColor]).
class ChatLinkText extends StatefulWidget {
  const ChatLinkText(this.text, {super.key, required this.style, required this.linkColor, required this.onOpen});

  final String text;
  final TextStyle style;
  final Color linkColor;
  final NexusChatLinkOpener onOpen;

  @override
  State<ChatLinkText> createState() => _ChatLinkTextState();
}

class _ChatLinkTextState extends State<ChatLinkText> {
  final _recognizers = <TapGestureRecognizer>[];

  @override
  void dispose() {
    _clear();
    super.dispose();
  }

  void _clear() {
    for (final r in _recognizers) {
      r.dispose();
    }
    _recognizers.clear();
  }

  TapGestureRecognizer _tap(Uri uri) {
    final r = TapGestureRecognizer()..onTap = () => unawaited(widget.onOpen(uri));
    _recognizers.add(r);
    return r;
  }

  @override
  Widget build(BuildContext context) {
    _clear();
    final parts = chatLinkParts(widget.text);
    if (!parts.any((p) => p.isLink)) return Text(widget.text, style: widget.style);
    return Text.rich(
      TextSpan(
        style: widget.style,
        children: [
          for (final p in parts)
            if (p.isLink)
              TextSpan(
                text: p.text,
                style: TextStyle(color: widget.linkColor, decoration: TextDecoration.underline, decorationColor: widget.linkColor),
                recognizer: _tap(p.href!),
                semanticsLabel: p.text,
              )
            else
              TextSpan(text: p.text),
        ],
      ),
    );
  }
}
