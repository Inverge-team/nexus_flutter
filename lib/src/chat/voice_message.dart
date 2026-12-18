/// Voice messages in the chat UI: recording one ([VoiceRecorder]) and playing
/// one in its bubble ([VoiceMessagePlayer]).
///
/// Recordings are AAC in an `.m4a` file — small (≈ 0.25 MB a minute at speech
/// quality) and playable everywhere: iOS, Android, the website widget and the
/// Agents Workspace. The microphone permission is asked for the first time the
/// user taps the microphone (the app must declare it: `RECORD_AUDIO` on
/// Android, `NSMicrophoneUsageDescription` on iOS — the same as for Voice calls).
library;

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:record/record.dart';

import '../../nexus_platform_interface.dart';
import '../logging.dart';
import 'chat_client.dart';
import 'chat_models.dart';

/// What happened when recording was asked to start.
enum VoiceStart {
  /// Recording.
  started,

  /// The microphone permission dialog was just shown — the finger that held
  /// the button has been interrupted, so this hold records nothing (hold again).
  askedPermission,

  /// The user refused the microphone.
  denied,

  /// The app can't record (no microphone description on iOS, no recorder).
  unavailable,
}

/// Records one voice message at a time; it can be paused and resumed.
class VoiceRecorder {
  /// Recordings stop by themselves after this long (and are sent).
  static const maxLength = Duration(minutes: 5);

  /// Shorter than this is a tap, not a message.
  static const minLength = Duration(milliseconds: 600);

  final AudioRecorder _recorder = AudioRecorder();
  String? _path;
  bool _active = false;
  Duration _recorded = Duration.zero;
  DateTime? _segmentStart;

  /// A recording is open (running or paused).
  bool get recording => _active;

  bool get paused => _active && _segmentStart == null;

  /// How much has been recorded (pauses don't count).
  Duration get elapsed => _recorded + (_segmentStart == null ? Duration.zero : DateTime.now().difference(_segmentStart!));

  Future<VoiceStart> start() async {
    if (_active) return VoiceStart.started;
    // iOS kills an app that opens the microphone without NSMicrophoneUsageDescription
    // in its Info.plist — check before touching it (null: not iOS / older native side).
    final native = await NexusPlatform.instance.micPermissionStatus().catchError((Object _) => null);
    if (native == 'missing_usage_description') {
      NexusLog.error('chat: NSMicrophoneUsageDescription is MISSING from the app\'s Info.plist — '
          'voice messages are off (iOS would terminate the app on recording). Add it to ios/Runner/Info.plist.');
      return VoiceStart.unavailable;
    }
    if (!await _recorder.hasPermission(request: false)) {
      // Like a messenger: the first hold only asks; the next one records.
      return await _recorder.hasPermission() ? VoiceStart.askedPermission : VoiceStart.denied;
    }
    final path = '${Directory.systemTemp.path}/nexus_voice_${DateTime.now().microsecondsSinceEpoch}.m4a';
    try {
      await _recorder.start(
        const RecordConfig(encoder: AudioEncoder.aacLc, bitRate: 32000, sampleRate: 16000, numChannels: 1, echoCancel: true, noiseSuppress: true),
        path: path,
      );
    } catch (e) {
      NexusLog.warn('chat: could not start recording: $e');
      return VoiceStart.unavailable;
    }
    _path = path;
    _active = true;
    _recorded = Duration.zero;
    _segmentStart = DateTime.now();
    return VoiceStart.started;
  }

  /// The microphone's level right now, 0 (silence) … 1 (loud) — for the wave.
  Future<double> level() async {
    if (!_active || paused) return 0;
    try {
      final a = await _recorder.getAmplitude();
      // dBFS: about -50 is quiet speech, 0 the loudest.
      return ((a.current + 50) / 50).clamp(0.0, 1.0);
    } catch (_) {
      return 0;
    }
  }

  Future<void> pause() async {
    if (!_active || paused) return;
    _recorded = elapsed;
    _segmentStart = null;
    await _recorder.pause();
  }

  Future<void> resume() async {
    if (!paused) return;
    _segmentStart = DateTime.now();
    await _recorder.resume();
  }

  /// Stop and return the recording's bytes, or null when it was too short to
  /// be a message ([minLength]) or nothing was recorded.
  Future<({Uint8List bytes, Duration length})?> stop() async {
    if (!_active) return null;
    final length = elapsed;
    _active = false;
    _segmentStart = null;
    final path = await _recorder.stop() ?? _path;
    _path = null;
    if (path == null) return null;
    final file = File(path);
    try {
      if (length < minLength || !await file.exists()) return null;
      return (bytes: await file.readAsBytes(), length: length);
    } finally {
      unawaited(_deleteQuietly(file));
    }
  }

  static Future<void> _deleteQuietly(File f) async {
    try {
      if (await f.exists()) await f.delete();
    } catch (_) {}
  }

  /// Stop and throw the recording away.
  Future<void> cancel() async {
    if (!_active) return;
    _active = false;
    _segmentStart = null;
    final path = _path;
    _path = null;
    await _recorder.cancel();
    if (path != null) unawaited(_deleteQuietly(File(path)));
  }

  Future<void> dispose() async {
    await cancel();
    await _recorder.dispose();
  }
}

/// A voice message in a chat bubble: play / pause, a seek bar and the time.
/// Only one plays at a time; an expired link is renewed and retried once.
class VoiceMessagePlayer extends StatefulWidget {
  const VoiceMessagePlayer({
    super.key,
    required this.chat,
    required this.threadId,
    required this.eventId,
    required this.file,
    required this.color,
    required this.trackColor,
    required this.playLabel,
    required this.pauseLabel,
    required this.errorText,
  });

  final NexusChat chat;
  final String threadId;
  final String eventId;
  final ChatFile file;
  final Color color;
  final Color trackColor;
  final String playLabel;
  final String pauseLabel;
  final String errorText;

  @override
  State<VoiceMessagePlayer> createState() => _VoiceMessagePlayerState();
}

class _VoiceMessagePlayerState extends State<VoiceMessagePlayer> {
  /// The one that is playing — starting another pauses it.
  static _VoiceMessagePlayerState? _current;

  AudioPlayer? _player;
  final List<StreamSubscription<Object?>> _subs = [];
  PlayerState _state = PlayerState.stopped;
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;
  bool _loading = false;
  bool _failed = false;

  AudioPlayer _ensurePlayer() {
    final existing = _player;
    if (existing != null) return existing;
    final p = AudioPlayer();
    _subs
      ..add(p.onPlayerStateChanged.listen((s) => mounted ? setState(() => _state = s) : null))
      ..add(p.onPositionChanged.listen((d) => mounted ? setState(() => _position = d) : null))
      ..add(p.onDurationChanged.listen((d) => mounted ? setState(() => _duration = d) : null))
      ..add(p.onPlayerComplete.listen((_) => mounted ? setState(() => _position = Duration.zero) : null));
    return _player = p;
  }

  Future<void> _toggle() async {
    final p = _ensurePlayer();
    if (_state == PlayerState.playing) {
      await p.pause();
      return;
    }
    if (_current != null && _current != this) await _current!._player?.pause();
    _current = this;
    if (_state == PlayerState.paused) {
      await p.resume();
      return;
    }
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      await _play(p, widget.file, retry: true);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _play(AudioPlayer p, ChatFile file, {required bool retry}) async {
    final expired = file.expiresAt != null && file.expiresAt!.isBefore(DateTime.now().add(const Duration(seconds: 30)));
    if (expired && retry) {
      final fresh = await widget.chat.refreshFile(widget.threadId, widget.eventId, file.id);
      if (fresh == null) throw StateError('voice message is gone');
      return _play(p, fresh, retry: false);
    }
    try {
      await p.play(UrlSource(widget.chat.fileUrl(file), mimeType: file.mime));
    } catch (_) {
      if (!retry) rethrow;
      // The link may have been revoked or expired early: renew it once.
      final fresh = await widget.chat.refreshFile(widget.threadId, widget.eventId, file.id);
      if (fresh == null) rethrow;
      await _play(p, fresh, retry: false);
    }
  }

  @override
  void dispose() {
    if (_current == this) _current = null;
    for (final s in _subs) {
      unawaited(s.cancel());
    }
    unawaited(_player?.dispose());
    super.dispose();
  }

  static String _clock(Duration d) => '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final playing = _state == PlayerState.playing;
    final total = _duration.inMilliseconds;
    final shown = playing || _state == PlayerState.paused ? _position : _duration;
    return SizedBox(
      width: 220,
      child: Row(
        children: [
          SizedBox(
            width: 36,
            height: 36,
            child: _loading
                ? Padding(padding: const EdgeInsets.all(9), child: CircularProgressIndicator(strokeWidth: 2, color: widget.color))
                : IconButton(
                    padding: EdgeInsets.zero,
                    tooltip: playing ? widget.pauseLabel : widget.playLabel,
                    onPressed: _toggle,
                    icon: Icon(_failed ? Iconsax.danger_copy : (playing ? Iconsax.pause : Iconsax.play), color: widget.color, size: _failed ? 22 : 24),
                  ),
          ),
          Expanded(
            child: _failed
                ? Text(widget.errorText, style: TextStyle(fontSize: 12, color: widget.color))
                : SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      trackHeight: 3,
                      thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
                      overlayShape: SliderComponentShape.noOverlay,
                      activeTrackColor: widget.color,
                      inactiveTrackColor: widget.trackColor,
                      thumbColor: widget.color,
                    ),
                    child: Slider(
                      value: total == 0 ? 0 : (_position.inMilliseconds / total).clamp(0.0, 1.0),
                      onChanged: total == 0 ? null : (v) => _player?.seek(Duration(milliseconds: (v * total).round())),
                    ),
                  ),
          ),
          if (!_failed)
            Padding(
              padding: const EdgeInsetsDirectional.only(start: 6),
              child: Text(_clock(shown), style: TextStyle(fontSize: 12, color: widget.color, fontFeatures: const [FontFeature.tabularFigures()])),
            ),
        ],
      ),
    );
  }
}
