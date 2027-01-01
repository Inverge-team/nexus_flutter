/// Files in the ready-made chat UI: picking them, showing pictures in place
/// (tap = full screen), and file tiles that open the file.
library;

import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import 'chat_client.dart';
import 'chat_models.dart';

/// Opens a received file. [url] is a short-lived signed link to it.
typedef NexusChatFileOpener = Future<void> Function(ChatFile file, String url);

/// What the user picked, ready to send — or why some of it can't be.
class PickedFiles {
  const PickedFiles(this.files, {this.tooLarge = 0, this.tooMany = false});
  final List<ChatAttachment> files;

  /// How many picked files were over [NexusChat.maxFileBytes] (left out).
  final int tooLarge;

  /// More than [NexusChat.maxFilesPerMessage] were picked (the rest left out).
  final bool tooMany;
}

/// The extensions the server accepts — the document picker offers only these.
const chatFileExtensions = [
  'jpg', 'jpeg', 'png', 'gif', 'webp', 'heic', //
  'mp4', 'mov', 'm4a', 'aac', 'mp3', 'wav', 'ogg', //
  'pdf', 'txt', 'csv', 'docx', 'xlsx', 'pptx',
];

/// Pick files with the system picker: [media] = the photo/video gallery,
/// otherwise documents. Null when the user cancelled.
Future<PickedFiles?> pickChatFiles({required bool media}) async {
  final picked = await FilePicker.pickFiles(
    type: media ? FileType.media : FileType.custom,
    allowedExtensions: media ? null : chatFileExtensions,
    // iPhone photos are HEIC and videos HEVC: ask for JPEG / H.264, which every
    // phone and browser on the other side can show.
    darwinOptions: const DarwinOptions(assetRepresentationMode: DarwinAssetRepresentationMode.compatible),
  );
  if (picked.isEmpty) return null;
  final files = <ChatAttachment>[];
  var tooLarge = 0;
  for (final f in picked.take(NexusChat.maxFilesPerMessage)) {
    final size = await f.length();
    if (size != null && size > NexusChat.maxFileBytes) {
      tooLarge++;
      continue;
    }
    final bytes = await f.readAsBytes();
    if (bytes.length > NexusChat.maxFileBytes) {
      tooLarge++;
      continue;
    }
    if (bytes.isNotEmpty) files.add(ChatAttachment(bytes, f.name));
  }
  return PickedFiles(files, tooLarge: tooLarge, tooMany: picked.length > NexusChat.maxFilesPerMessage);
}

/// The default way to open a file: the system's browser / viewer, which shows
/// or downloads it.
Future<void> openChatFileExternally(ChatFile file, String url) async {
  if (!await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication)) {
    throw StateError('no app can open ${file.mime}');
  }
}

/// `1.2 MB`, `340 KB` — unit symbols, the same in every language.
String formatChatFileSize(int bytes) {
  if (bytes >= 1024 * 1024) return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB'; // l10n-ignore: unit symbol
  if (bytes >= 1024) return '${(bytes / 1024).round()} KB'; // l10n-ignore: unit symbol
  return '$bytes B'; // l10n-ignore: unit symbol
}

IconData chatFileIcon(ChatFile f) {
  if (f.isVideo) return Iconsax.video_copy;
  if (f.isAudio) return Iconsax.music_copy;
  if (f.kind == 'image' || f.mime.startsWith('image/')) return Iconsax.gallery_copy;
  return Iconsax.document_text_copy;
}

/// A picture in a message: loads its signed link (renewed when it expired)
/// and opens full screen on tap.
class ChatImageAttachment extends StatefulWidget {
  const ChatImageAttachment({
    super.key,
    required this.chat,
    required this.threadId,
    required this.eventId,
    required this.file,
    required this.placeholderColor,
    required this.iconColor,
    required this.label,
    required this.errorText,
    required this.closeLabel,
  });

  final NexusChat chat;
  final String threadId;
  final String eventId;
  final ChatFile file;
  final Color placeholderColor;
  final Color iconColor;

  /// For screen readers ("Photo").
  final String label;
  final String errorText;
  final String closeLabel;

  @override
  State<ChatImageAttachment> createState() => _ChatImageAttachmentState();
}

class _ChatImageAttachmentState extends State<ChatImageAttachment> {
  String? _url;
  bool _failed = false;
  bool _renewed = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load(widget.file));
  }

  Future<void> _load(ChatFile f) async {
    try {
      final url = await widget.chat.fileLink(widget.threadId, widget.eventId, f);
      if (!mounted) return;
      setState(() {
        _url = url;
        _failed = url == null;
      });
    } catch (e) {
      debugPrint('NexusChatView: could not load a picture: $e');
      if (mounted) setState(() => _failed = true);
    }
  }

  /// The link may have expired while the screen was open: renew it once.
  /// Called from the image's error builder, so it never changes state during
  /// the build itself.
  void _broken() {
    if (_renewed) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_failed) setState(() => _failed = true);
      });
      return;
    }
    _renewed = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        final fresh = await widget.chat.refreshFile(widget.threadId, widget.eventId, widget.file.id);
        if (!mounted) return;
        setState(() {
          _url = fresh?.url == null ? null : widget.chat.fileUrl(fresh!);
          _failed = _url == null;
        });
      } catch (_) {
        if (mounted) setState(() => _failed = true);
      }
    });
  }

  void _openFullScreen() {
    final url = _url;
    if (url == null) return;
    unawaited(Navigator.of(context).push(PageRouteBuilder<void>(
      opaque: false,
      barrierColor: Colors.black,
      pageBuilder: (_, _, _) => _ImageViewer(url: url, heroTag: _heroTag, closeLabel: widget.closeLabel, errorText: widget.errorText),
      transitionsBuilder: (_, a, _, child) => FadeTransition(opacity: a, child: child),
    )));
  }

  Object get _heroTag => 'nexus-chat-image-${widget.eventId}-${widget.file.id}';

  @override
  Widget build(BuildContext context) {
    final url = _url;
    Widget child;
    if (_failed) {
      child = _box(Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Iconsax.gallery_slash_copy, color: widget.iconColor),
          const SizedBox(height: 6),
          Text(widget.errorText, textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: widget.iconColor)),
        ],
      ));
    } else if (url == null) {
      child = _box(SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: widget.iconColor)));
    } else {
      child = Hero(
        tag: _heroTag,
        child: Image.network(
          url,
          fit: BoxFit.cover,
          gaplessPlayback: true,
          loadingBuilder: (_, img, progress) => progress == null ? img : _box(SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: widget.iconColor))),
          errorBuilder: (_, _, _) {
            _broken();
            return _box(SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: widget.iconColor)));
          },
        ),
      );
    }
    return Semantics(
      image: true,
      button: url != null && !_failed,
      label: widget.label,
      child: GestureDetector(
        onTap: url != null && !_failed ? _openFullScreen : null,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 240, maxHeight: 300, minWidth: 120, minHeight: 90),
            child: child,
          ),
        ),
      ),
    );
  }

  Widget _box(Widget child) => Container(width: 220, height: 160, color: widget.placeholderColor, alignment: Alignment.center, padding: const EdgeInsets.all(12), child: child);
}

class _ImageViewer extends StatelessWidget {
  const _ImageViewer({required this.url, required this.heroTag, required this.closeLabel, required this.errorText});
  final String url;
  final Object heroTag;
  final String closeLabel;
  final String errorText;

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          children: [
            Positioned.fill(
              child: InteractiveViewer(
                maxScale: 5,
                child: Center(
                  child: Hero(
                    tag: heroTag,
                    child: Image.network(
                      url,
                      fit: BoxFit.contain,
                      errorBuilder: (_, _, _) => Text(errorText, style: const TextStyle(color: Colors.white70)),
                    ),
                  ),
                ),
              ),
            ),
            SafeArea(
              child: Align(
                alignment: AlignmentDirectional.topStart,
                child: IconButton(
                  tooltip: closeLabel,
                  onPressed: () => Navigator.of(context).maybePop(),
                  icon: const Icon(Iconsax.close_circle, color: Colors.white, size: 30),
                ),
              ),
            ),
          ],
        ),
      );
}

/// A file in a message (document, video, audio that isn't a voice message…):
/// icon, name and size; tap opens it.
class ChatFileAttachment extends StatefulWidget {
  const ChatFileAttachment({super.key, required this.file, required this.color, required this.mutedColor, this.open});

  final ChatFile file;
  final Color color;
  final Color mutedColor;

  /// Null while the message is still being sent (not tappable yet).
  final Future<void> Function()? open;

  @override
  State<ChatFileAttachment> createState() => _ChatFileAttachmentState();
}

class _ChatFileAttachmentState extends State<ChatFileAttachment> {
  bool _opening = false;

  Future<void> _tap() async {
    if (_opening) return;
    setState(() => _opening = true);
    try {
      await widget.open!();
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final f = widget.file;
    return Semantics(
      button: widget.open != null,
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: widget.open == null ? null : _tap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(color: widget.color.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(10)),
                alignment: Alignment.center,
                child: _opening
                    ? SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: widget.color))
                    : Icon(chatFileIcon(f), color: widget.color, size: 22),
              ),
              const SizedBox(width: 10),
              Flexible(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(f.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: widget.color)),
                    const SizedBox(height: 2),
                    Text(formatChatFileSize(f.size), style: TextStyle(fontSize: 12, color: widget.mutedColor)),
                  ],
                ),
              ),
              const SizedBox(width: 4),
            ],
          ),
        ),
      ),
    );
  }
}
