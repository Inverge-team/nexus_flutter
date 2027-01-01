/// The chat's message box, with messenger-style voice messages:
///
///   * **hold** the microphone to record, **release** to send
///   * **slide sideways** (towards the start of the line — left, or right in
///     Arabic/Kurdish) to cancel
///   * **slide up** to lock: keep recording hands-free, then pause/resume,
///     delete or send
///   * a quick **tap** shows "Hold to record, release to send"
///
/// With a screen reader on, a tap starts a locked recording straight away (a
/// hold-and-slide gesture isn't practical there).
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';

import 'chat_files.dart';
import 'chat_models.dart';
import 'voice_message.dart';

/// Colours the composer draws with (from the chat theme).
class ChatComposerStyle {
  const ChatComposerStyle({
    required this.primary,
    required this.onPrimary,
    required this.surface,
    required this.text,
    required this.muted,
    required this.error,
  });
  final Color primary, onPrimary, surface, text, muted, error;
}

/// The composer's texts (already translated).
class ChatComposerTexts {
  const ChatComposerTexts({
    required this.hint,
    required this.send,
    required this.recordVoice,
    required this.slideToCancel,
    required this.holdToRecord,
    required this.pauseRecording,
    required this.resumeRecording,
    required this.deleteRecording,
    required this.micDenied,
    required this.voiceNotSent,
    this.attach = '',
    this.attachMedia = '',
    this.attachFile = '',
    this.fileTooLarge = '',
    this.tooManyFiles = '',
    this.fileRefused = '',
    this.fileNotSent = '',
  });

  /// The attach button and its messages (used only with [ChatComposer.onSendFiles]).
  final String attach, attachMedia, attachFile, fileTooLarge, tooManyFiles, fileRefused, fileNotSent;
  final String hint,
      send,
      recordVoice,
      slideToCancel,
      holdToRecord,
      pauseRecording,
      resumeRecording,
      deleteRecording,
      micDenied,
      voiceNotSent;
}

enum _Mode { idle, starting, holding, locked }

class ChatComposer extends StatefulWidget {
  const ChatComposer({
    super.key,
    required this.controller,
    required this.enabled,
    required this.style,
    required this.texts,
    required this.onChanged,
    required this.onSendText,
    required this.onSendVoice,
    this.onSendFiles,
    this.pickFiles = pickChatFiles,
    this.replyPreview,
    this.focusNode,
  });

  final TextEditingController controller;
  final bool enabled;
  final ChatComposerStyle style;
  final ChatComposerTexts texts;
  final ValueChanged<String> onChanged;
  final VoidCallback onSendText;

  /// Upload and send a finished recording; throw to report a failure.
  final Future<void> Function(Uint8List bytes) onSendVoice;

  /// Upload and send picked files as one message; throw to report a failure.
  /// Null hides the attach button.
  final Future<void> Function(List<ChatAttachment> files)? onSendFiles;

  /// Shows the system picker (gallery when `media`, else documents).
  final Future<PickedFiles?> Function({required bool media}) pickFiles;

  /// What the next message replies to — shown on top of the message box
  /// (text, voice messages and files all go as the reply).
  final Widget? replyPreview;

  /// The message box's focus (the chat focuses it when a reply starts).
  final FocusNode? focusNode;

  @override
  State<ChatComposer> createState() => ChatComposerState();
}

@visibleForTesting
class ChatComposerState extends State<ChatComposer> {
  /// How far to slide (logical pixels) to cancel / to lock.
  static const cancelDistance = 110.0;
  static const lockDistance = 90.0;

  final _voice = VoiceRecorder();
  _Mode _mode = _Mode.idle;
  int _pointer = -1;
  Offset _origin = Offset.zero;
  Offset _drag = Offset.zero;
  bool _releasedEarly = false;
  int _uploading = 0;
  Timer? _tick;
  Timer? _noteTimer;
  String? _note;
  bool _noteIsError = false;

  /// The recording's levels, one bar per tick — drawn as its wave.
  final List<double> _levels = [];

  @override
  void dispose() {
    _tick?.cancel();
    _noteTimer?.cancel();
    unawaited(_voice.dispose());
    super.dispose();
  }

  bool get _rtl => Directionality.of(context) == TextDirection.rtl;

  /// How far the finger moved towards the start of the line (cancel), ≥ 0.
  double get _towardsStart =>
      (_rtl ? _drag.dx : -_drag.dx).clamp(0.0, double.infinity);

  /// How far the finger moved up (lock), ≥ 0.
  double get _up => (-_drag.dy).clamp(0.0, double.infinity);

  void _say(String text, {bool error = false}) {
    _noteTimer?.cancel();
    setState(() {
      _note = text;
      _noteIsError = error;
    });
    if (!error) {
      _noteTimer = Timer(
        const Duration(seconds: 3),
        () => mounted ? setState(() => _note = null) : null,
      );
    }
  }

  // ── the gesture ─────────────────────────────────────────────────────────

  Future<void> _down(PointerDownEvent e) async {
    if (!widget.enabled || _mode != _Mode.idle) return;
    final accessible =
        MediaQuery.maybeOf(context)?.accessibleNavigation ?? false;
    _pointer = e.pointer;
    _origin = e.position;
    _drag = Offset.zero;
    _releasedEarly = false;
    _noteTimer?.cancel();
    setState(() {
      _mode = _Mode.starting;
      _note = null;
    });
    final result = await _voice.start();
    if (!mounted) return;
    switch (result) {
      case VoiceStart.started:
        unawaited(HapticFeedback.mediumImpact());
        _levels.clear();
        _tick = Timer.periodic(const Duration(milliseconds: 120), (_) async {
          if (!mounted) return;
          if (_voice.elapsed >= VoiceRecorder.maxLength) {
            unawaited(_send());
            return;
          }
          if (!_voice.paused) _levels.add(await _voice.level());
          if (mounted) setState(() {});
        });
        if (accessible) {
          setState(() => _mode = _Mode.locked);
        } else if (_releasedEarly) {
          // Let go before the microphone was ready: that was a tap.
          await _discard();
          _say(widget.texts.holdToRecord);
        } else {
          setState(() => _mode = _Mode.holding);
        }
      case VoiceStart.askedPermission:
        setState(() => _mode = _Mode.idle);
        _say(widget.texts.holdToRecord);
      case VoiceStart.denied:
      case VoiceStart.unavailable:
        setState(() => _mode = _Mode.idle);
        _say(widget.texts.micDenied, error: true);
    }
  }

  void _move(PointerMoveEvent e) {
    if (e.pointer != _pointer ||
        (_mode != _Mode.holding && _mode != _Mode.starting)) {
      return;
    }
    setState(() => _drag = e.position - _origin);
    if (_mode != _Mode.holding) return;
    if (_towardsStart >= cancelDistance) {
      unawaited(HapticFeedback.heavyImpact());
      unawaited(_discard());
    } else if (_up >= lockDistance) {
      unawaited(HapticFeedback.lightImpact());
      setState(() {
        _mode = _Mode.locked;
        _drag = Offset.zero;
      });
    }
  }

  void _release(PointerUpEvent e) {
    if (e.pointer != _pointer) return;
    _pointer = -1;
    switch (_mode) {
      case _Mode.starting:
        _releasedEarly = true;
      case _Mode.holding:
        if (_voice.elapsed < VoiceRecorder.minLength) {
          unawaited(_discard());
          _say(widget.texts.holdToRecord);
        } else {
          unawaited(_send());
        }
      case _Mode.idle:
      case _Mode.locked:
        break;
    }
  }

  void _cancelled(PointerCancelEvent e) {
    if (e.pointer != _pointer) return;
    _pointer = -1;
    if (_mode == _Mode.starting) _releasedEarly = true;
    // The system took the touch (a dialog, a call…): a held recording is dropped, a locked one goes on.
    if (_mode == _Mode.holding) unawaited(_discard());
  }

  // ── finishing ───────────────────────────────────────────────────────────

  Future<void> _discard() async {
    _tick?.cancel();
    setState(() {
      _mode = _Mode.idle;
      _drag = Offset.zero;
    });
    await _voice.cancel();
  }

  Future<void> _send() async {
    _tick?.cancel();
    setState(() {
      _mode = _Mode.idle;
      _drag = Offset.zero;
      _uploading++;
    });
    try {
      final rec = await _voice.stop();
      if (rec != null) await widget.onSendVoice(rec.bytes);
    } catch (e) {
      debugPrint('NexusChatView: could not send the voice message: $e');
      if (mounted) _say(widget.texts.voiceNotSent, error: true);
    } finally {
      if (mounted) setState(() => _uploading--);
    }
  }

  Future<void> _togglePause() async {
    if (_voice.paused) {
      await _voice.resume();
    } else {
      await _voice.pause();
    }
    if (mounted) setState(() {});
  }

  // ── files ───────────────────────────────────────────────────────────────

  Future<void> _attach() async {
    final st = widget.style;
    final t = widget.texts;
    FocusScope.of(context).unfocus();
    final media = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: Icon(Iconsax.gallery_copy, color: st.primary),
              title: Text(t.attachMedia),
              onTap: () => Navigator.of(ctx).pop(true),
            ),
            ListTile(
              leading: Icon(Iconsax.document_text_copy, color: st.primary),
              title: Text(t.attachFile),
              onTap: () => Navigator.of(ctx).pop(false),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (media == null || !mounted) return;
    final PickedFiles? picked;
    try {
      picked = await widget.pickFiles(media: media);
    } catch (e) {
      debugPrint('NexusChatView: the file picker failed: $e');
      if (mounted) _say(t.fileNotSent, error: true);
      return;
    }
    if (picked == null || !mounted) return;
    if (picked.tooLarge > 0) {
      _say(t.fileTooLarge, error: true);
    } else if (picked.tooMany) {
      _say(t.tooManyFiles, error: true);
    }
    if (picked.files.isEmpty) return;
    setState(() => _uploading++);
    try {
      await widget.onSendFiles!(picked.files);
    } catch (e) {
      debugPrint('NexusChatView: could not send the file: $e');
      if (mounted) {
        final refused = e is ChatException && (e.status == 400 || e.status == 413 || e.status == 415);
        _say(e is ChatException && e.code == 'file_too_large' ? t.fileTooLarge : (refused ? t.fileRefused : t.fileNotSent), error: true);
      }
    } finally {
      if (mounted) setState(() => _uploading--);
    }
  }

  // ── drawing ─────────────────────────────────────────────────────────────

  static String _clock(Duration d) =>
      '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final st = widget.style;
    final t = widget.texts;
    final hasText = widget.controller.text.trim().isNotEmpty;
    final recording = _mode == _Mode.holding || _mode == _Mode.starting;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (_note != null)
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(16, 6, 8, 0),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    _note!,
                    style: TextStyle(
                      fontSize: 12,
                      color: _noteIsError ? st.error : st.muted,
                    ),
                  ),
                ),
                if (_noteIsError)
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    onPressed: () => setState(() => _note = null),
                    icon: Icon(
                      Iconsax.close_circle_copy,
                      size: 16,
                      color: st.muted,
                    ),
                  ),
              ],
            ),
          ),
        if (widget.replyPreview != null)
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(12, 8, 12, 0),
            child: widget.replyPreview!,
          ),
        if (_mode == _Mode.locked)
          _lockedPanel(st, t)
        else
          Container(
            padding: const EdgeInsetsDirectional.fromSTEB(12, 8, 8, 8),
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: st.surface)),
            ),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    if (widget.onSendFiles != null && _mode == _Mode.idle)
                      Padding(
                        padding: const EdgeInsetsDirectional.only(end: 2),
                        child: SizedBox(
                          width: 44,
                          height: 48,
                          child: IconButton(
                            tooltip: t.attach,
                            onPressed: widget.enabled ? _attach : null,
                            icon: Icon(Iconsax.paperclip_2_copy, color: st.muted),
                          ),
                        ),
                      ),
                    Expanded(
                      child: switch (_mode) {
                        _Mode.holding || _Mode.starting => _holdingBar(st, t),
                        _Mode.idle || _Mode.locked => _textField(st, t),
                      },
                    ),
                    const SizedBox(width: 6),
                    // ONE slot for the button, so the finger holding the microphone keeps its gesture
                    // while the bar beside it changes.
                    SizedBox(
                      width: 48,
                      height: 48,
                      child: _button(st, t, hasText, recording),
                    ),
                  ],
                ),
                if (_mode == _Mode.holding) _lockHint(st),
              ],
            ),
          ),
      ],
    );
  }

  Widget _textField(ChatComposerStyle st, ChatComposerTexts t) => TextField(
    controller: widget.controller,
    focusNode: widget.focusNode,
    enabled: widget.enabled,
    minLines: 1,
    maxLines: 5,
    maxLength: 4000,
    textCapitalization: TextCapitalization.sentences,
    style: TextStyle(color: st.text),
    onChanged: (v) {
      widget.onChanged(v);
      setState(
        () {},
      ); // the microphone turns into send as soon as there is text
    },
    decoration: InputDecoration(
      hintText: t.hint,
      hintStyle: TextStyle(color: st.muted),
      counterText: '',
      filled: true,
      fillColor: st.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(24),
        borderSide: BorderSide.none,
      ),
    ),
  );

  Widget _holdingBar(ChatComposerStyle st, ChatComposerTexts t) {
    final progress = (_towardsStart / cancelDistance).clamp(0.0, 1.0);
    final shift = _towardsStart.clamp(0.0, cancelDistance);
    return SizedBox(
      height: 48,
      child: Row(
        children: [
          const SizedBox(width: 4),
          _RecordingDot(color: st.error, running: _mode == _Mode.holding),
          const SizedBox(width: 8),
          Text(
            _clock(_voice.elapsed),
            style: TextStyle(
              fontSize: 16,
              color: st.text,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          Expanded(
            child: Opacity(
              opacity: 1 - progress * 0.8,
              child: Transform.translate(
                // Follows the finger towards the start of the line.
                offset: Offset(_rtl ? shift : -shift, 0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    _Mirrored(
                      rtl: _rtl,
                      child: Icon(
                        Iconsax.arrow_left_2_copy,
                        size: 18,
                        color: st.muted,
                      ),
                    ),
                    Flexible(
                      child: Text(
                        t.slideToCancel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: st.muted),
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Locked (hands-free): the wave and the time on top; delete, Pause/Resume
  /// and send below — the layout people know from their messenger.
  Widget _lockedPanel(ChatComposerStyle st, ChatComposerTexts t) {
    final paused = _voice.paused;
    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(12, 10, 12, 10),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: st.surface)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: 36,
            child: Row(
              children: [
                _RecordingDot(
                  color: paused ? st.muted : st.error,
                  running: !paused,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _Waveform(levels: _levels, color: st.muted, rtl: _rtl),
                ),
                const SizedBox(width: 10),
                Text(
                  _clock(_voice.elapsed),
                  style: TextStyle(
                    fontSize: 16,
                    color: st.text,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Tooltip(
                message: t.deleteRecording,
                child: Material(
                  color: st.error.withValues(alpha: 0.14),
                  shape: const CircleBorder(),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: _discard,
                    child: SizedBox(
                      width: 52,
                      height: 52,
                      child: Icon(
                        Iconsax.trash_copy,
                        color: st.error,
                        size: 24,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Material(
                  color: st.primary.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(26),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(26),
                    onTap: _togglePause,
                    child: SizedBox(
                      height: 52,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            paused
                                ? Iconsax.microphone_2_copy
                                : Iconsax.pause_copy,
                            color: st.primary,
                            size: 22,
                          ),
                          const SizedBox(width: 10),
                          Text(
                            paused ? t.resumeRecording : t.pauseRecording,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w500,
                              color: st.primary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              SizedBox(
                width: 52,
                height: 52,
                child: IconButton.filled(
                  tooltip: t.send,
                  onPressed: _send,
                  style: IconButton.styleFrom(backgroundColor: st.primary),
                  icon: _Mirrored(
                    rtl: _rtl,
                    child: Icon(Iconsax.send_1, color: st.onPrimary, size: 22),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// The padlock above the held microphone; it rises as the finger slides up.
  Widget _lockHint(ChatComposerStyle st) {
    final progress = (_up / lockDistance).clamp(0.0, 1.0);
    return PositionedDirectional(
      end: 4,
      bottom: 64 + progress * 24,
      child: IgnorePointer(
        child: Container(
          width: 40,
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: st.surface,
            borderRadius: BorderRadius.circular(20),
            boxShadow: const [
              BoxShadow(
                blurRadius: 6,
                color: Color(0x33000000),
                offset: Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                progress >= 1 ? Iconsax.lock_copy : Iconsax.unlock_copy,
                size: 20,
                color: st.muted,
              ),
              SizedBox(height: 4 + (1 - progress) * 10),
              Icon(Iconsax.arrow_up_2_copy, size: 18, color: st.muted),
            ],
          ),
        ),
      ),
    );
  }

  Widget _button(
    ChatComposerStyle st,
    ChatComposerTexts t,
    bool hasText,
    bool recording,
  ) {
    if (_mode == _Mode.locked) {
      return IconButton.filled(
        tooltip: t.send,
        onPressed: _send,
        style: IconButton.styleFrom(backgroundColor: st.primary),
        icon: _Mirrored(
          rtl: _rtl,
          child: Icon(Iconsax.send_1, color: st.onPrimary, size: 20),
        ),
      );
    }
    if (hasText && !recording) {
      return IconButton.filled(
        tooltip: t.send,
        onPressed: widget.enabled ? widget.onSendText : null,
        style: IconButton.styleFrom(backgroundColor: st.primary),
        icon: _Mirrored(
          rtl: _rtl,
          child: Icon(Iconsax.send_1, color: st.onPrimary, size: 20),
        ),
      );
    }
    if (_uploading > 0 && !recording) {
      return Padding(
        padding: const EdgeInsets.all(14),
        child: CircularProgressIndicator(strokeWidth: 2, color: st.primary),
      );
    }
    // The microphone: raw pointer events, so the hold keeps going wherever the finger slides.
    final lift = Offset(
      _rtl
          ? _towardsStart.clamp(0.0, cancelDistance)
          : -_towardsStart.clamp(0.0, cancelDistance),
      -_up.clamp(0.0, lockDistance),
    );
    return Semantics(
      button: true,
      label: t.recordVoice,
      hint: t.holdToRecord,
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: _down,
        onPointerMove: _move,
        onPointerUp: _release,
        onPointerCancel: _cancelled,
        child: Transform.translate(
          offset: _mode == _Mode.holding ? lift * 0.35 : Offset.zero,
          child: AnimatedScale(
            scale: recording ? 1.5 : 1,
            duration: const Duration(milliseconds: 120),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: widget.enabled ? st.primary : st.muted,
                shape: BoxShape.circle,
              ),
              child: Center(
                child: Icon(
                  Iconsax.microphone_2,
                  color: st.onPrimary,
                  size: 22,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The red "recording" dot, pulsing while it records.
class _RecordingDot extends StatefulWidget {
  const _RecordingDot({required this.color, required this.running});
  final Color color;
  final bool running;

  @override
  State<_RecordingDot> createState() => _RecordingDotState();
}

class _RecordingDotState extends State<_RecordingDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
  );

  @override
  void initState() {
    super.initState();
    if (widget.running) _c.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(_RecordingDot old) {
    super.didUpdateWidget(old);
    if (widget.running && !_c.isAnimating) _c.repeat(reverse: true);
    if (!widget.running && _c.isAnimating) {
      _c
        ..stop()
        ..value = 1;
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: Tween(begin: 0.25, end: 1.0).animate(_c),
    child: Container(
      width: 10,
      height: 10,
      decoration: BoxDecoration(color: widget.color, shape: BoxShape.circle),
    ),
  );
}

/// Iconsax icons don't follow the reading direction by themselves: arrows and
/// "send" point the other way in Arabic and Kurdish.
class _Mirrored extends StatelessWidget {
  const _Mirrored({required this.rtl, required this.child});
  final bool rtl;
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      rtl ? Transform.flip(flipX: true, child: child) : child;
}

/// The recording's wave: one rounded bar per level, the newest at the end of
/// the line; older ones scroll off the start.
class _Waveform extends StatelessWidget {
  const _Waveform({
    required this.levels,
    required this.color,
    required this.rtl,
  });
  final List<double> levels;
  final Color color;
  final bool rtl;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _WavePainter(List.of(levels), color, rtl),
    size: Size.infinite,
  );
}

class _WavePainter extends CustomPainter {
  _WavePainter(this.levels, this.color, this.rtl);
  final List<double> levels;
  final Color color;
  final bool rtl;

  static const _bar = 3.0, _gap = 2.0;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeCap = StrokeCap.round
      ..strokeWidth = _bar;
    final fit = (size.width / (_bar + _gap)).floor();
    final shown = levels.length > fit
        ? levels.sublist(levels.length - fit)
        : levels;
    final mid = size.height / 2;
    for (var i = 0; i < shown.length; i++) {
      final x = i * (_bar + _gap) + _bar / 2;
      final h = (2 + shown[i] * (size.height - 4)) / 2;
      final dx = rtl ? size.width - x : x;
      canvas.drawLine(Offset(dx, mid - h), Offset(dx, mid + h), paint);
    }
  }

  @override
  bool shouldRepaint(_WavePainter old) =>
      old.levels.length != levels.length ||
      old.color != color ||
      old.rtl != rtl;
}
