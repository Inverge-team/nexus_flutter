// The messenger-style voice gesture: hold to record, release to send, slide
// sideways to cancel, slide up to lock. The recorder plugin is faked.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:nexus_flutter/src/chat/chat_composer.dart';

const _channel = MethodChannel('com.llfbandit.record/messages');

class _FakeRecorder {
  bool granted = true;
  bool grantOnRequest = true;
  final calls = <String>[];
  String? path;

  Future<Object?> handle(MethodCall call) async {
    calls.add(call.method);
    final args = (call.arguments as Map?) ?? const {};
    switch (call.method) {
      case 'hasPermission':
        if (args['request'] == true && !granted) granted = grantOnRequest;
        return granted;
      case 'start':
        path = args['path'] as String;
        File(path!).writeAsBytesSync(List.generate(2048, (i) => i % 256));
        return null;
      case 'stop':
        return path;
      case 'getAmplitude':
        return {'current': -20.0, 'max': -5.0};
      case 'isRecording':
      case 'isPaused':
        return false;
      default:
        return null;
    }
  }
}

void main() {
  late _FakeRecorder rec;
  late List<Uint8List> sent;

  setUp(() {
    rec = _FakeRecorder();
    sent = [];
  });

  Future<void> pumpComposer(WidgetTester tester, {TextDirection dir = TextDirection.ltr}) async {
    // Every recorder channel: its method channel and its per-recorder event channels
    // (named with a random id, so a catch-all handler).
    const codec = StandardMethodCodec();
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.allMessagesHandler = (String channel, MessageHandler? handler, ByteData? message) async {
      if (channel == _channel.name) {
        final call = codec.decodeMethodCall(message);
        return codec.encodeSuccessEnvelope(await rec.handle(call));
      }
      if (channel.startsWith('com.llfbandit.record/events/')) return codec.encodeSuccessEnvelope(null);
      return handler == null ? null : await handler(message);
    };
    addTearDown(() => messenger.allMessagesHandler = null);
    await tester.pumpWidget(MaterialApp(
      home: Directionality(
        textDirection: dir,
        child: Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: ChatComposer(
              controller: TextEditingController(),
              enabled: true,
              style: const ChatComposerStyle(primary: Colors.green, onPrimary: Colors.white, surface: Color(0xFFEEEEEE), text: Colors.black, muted: Colors.grey, error: Colors.red),
              texts: const ChatComposerTexts(
                hint: 'Write a message…',
                send: 'Send',
                recordVoice: 'Record a voice message',
                slideToCancel: 'Slide to cancel',
                holdToRecord: 'Hold to record, release to send',
                pauseRecording: 'Pause',
                resumeRecording: 'Resume',
                deleteRecording: 'Delete recording',
                micDenied: 'Allow the microphone to send voice messages.',
                voiceNotSent: 'Could not send the voice message.',
              ),
              onChanged: (_) {},
              onSendText: () {},
              onSendVoice: (b) async => sent.add(b),
            ),
          ),
        ),
      ),
    ));
  }

  Finder mic() => find.byIcon(Iconsax.microphone_2);

  /// Hold the microphone: press, let the recorder start, show the bar.
  Future<TestGesture> hold(WidgetTester tester) async {
    final g = await tester.startGesture(tester.getCenter(mic()));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pump();
    return g;
  }

  /// Real time passes (the recording length is measured on the wall clock).
  Future<void> wait(WidgetTester tester, int ms) async {
    await tester.runAsync(() => Future<void>.delayed(Duration(milliseconds: ms)));
    await tester.pump();
  }

  /// Let real file I/O and platform calls finish (each step hops between the
  /// real event loop and the test's fake clock).
  Future<void> settleIo(WidgetTester tester) async {
    for (var i = 0; i < 8; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 25)));
      await tester.pump();
    }
  }

  testWidgets('hold records, release sends', (tester) async {
    await pumpComposer(tester);
    final g = await hold(tester);
    expect(rec.calls, contains('start'));
    expect(find.text('Slide to cancel'), findsOneWidget);
    expect(find.byIcon(Iconsax.unlock_copy), findsOneWidget); // the padlock above the finger
    await wait(tester, 700);
    await g.up();
    await settleIo(tester);
    expect(rec.calls, contains('stop'));
    expect(sent, hasLength(1));
    expect(sent.single.length, 2048);
    expect(find.text('Slide to cancel'), findsNothing);
    expect(find.byType(TextField), findsOneWidget);
  });

  testWidgets('a quick tap records nothing and explains the gesture', (tester) async {
    await pumpComposer(tester);
    final g = await hold(tester);
    await g.up();
    await settleIo(tester);
    expect(sent, isEmpty);
    expect(rec.calls, contains('cancel'));
    expect(find.text('Hold to record, release to send'), findsOneWidget);
  });

  testWidgets('sliding towards the start of the line cancels', (tester) async {
    await pumpComposer(tester);
    final g = await hold(tester);
    await g.moveBy(const Offset(-60, 0));
    await tester.pump();
    expect(find.text('Slide to cancel'), findsOneWidget); // not far enough yet
    await g.moveBy(const Offset(-70, 0));
    await tester.pump();
    await settleIo(tester);
    expect(rec.calls, contains('cancel'));
    expect(find.text('Slide to cancel'), findsNothing);
    await wait(tester, 700);
    await g.up();
    await settleIo(tester);
    expect(sent, isEmpty, reason: 'releasing after a cancel sends nothing');
  });

  testWidgets('in Arabic and Kurdish (right-to-left) cancel is a slide to the right', (tester) async {
    await pumpComposer(tester, dir: TextDirection.rtl);
    final g = await hold(tester);
    await g.moveBy(const Offset(-130, 0)); // the wrong way for RTL: still recording
    await tester.pump();
    expect(find.text('Slide to cancel'), findsOneWidget);
    await g.moveBy(const Offset(260, 0));
    await tester.pump();
    await settleIo(tester);
    expect(rec.calls, contains('cancel'));
    await g.up();
  });

  testWidgets('sliding up locks: lift the finger, keep recording, pause, then send', (tester) async {
    await pumpComposer(tester);
    final g = await hold(tester);
    await g.moveBy(const Offset(0, -100));
    await tester.pump();
    expect(find.byTooltip('Delete recording'), findsOneWidget);
    expect(find.text('Pause'), findsOneWidget); // a text button, as in the messenger
    await g.up();
    await tester.pump();
    expect(find.byTooltip('Send'), findsOneWidget, reason: 'still recording after the finger is lifted');
    expect(rec.calls, isNot(contains('stop')));
    await wait(tester, 400);
    await tester.pump(const Duration(milliseconds: 300)); // the level is sampled on a timer
    await settleIo(tester);
    expect(rec.calls, contains('getAmplitude'), reason: 'the wave follows the microphone');
    await tester.tap(find.text('Pause'));
    await settleIo(tester);
    expect(rec.calls, contains('pause'));
    expect(find.text('Resume'), findsOneWidget);
    await tester.tap(find.text('Resume'));
    await settleIo(tester);
    expect(rec.calls, contains('resume'));
    await wait(tester, 400);
    await tester.tap(find.byTooltip('Send'));
    await settleIo(tester);
    expect(sent, hasLength(1));
  });

  testWidgets('a locked recording can be deleted', (tester) async {
    await pumpComposer(tester);
    final g = await hold(tester);
    await g.moveBy(const Offset(0, -100));
    await g.up();
    await tester.pump();
    await tester.tap(find.byTooltip('Delete recording'));
    await settleIo(tester);
    expect(rec.calls, contains('cancel'));
    expect(sent, isEmpty);
    expect(find.byType(TextField), findsOneWidget);
  });

  testWidgets('the first hold only asks for the microphone; nothing is recorded', (tester) async {
    rec.granted = false;
    await pumpComposer(tester);
    final g = await hold(tester);
    await g.up();
    await settleIo(tester);
    expect(rec.calls, isNot(contains('start')));
    expect(find.text('Hold to record, release to send'), findsOneWidget);
  });

  testWidgets('a refused microphone says how to fix it', (tester) async {
    rec
      ..granted = false
      ..grantOnRequest = false;
    await pumpComposer(tester);
    final g = await hold(tester);
    await g.up();
    await settleIo(tester);
    expect(rec.calls, isNot(contains('start')));
    expect(find.text('Allow the microphone to send voice messages.'), findsOneWidget);
  });

  testWidgets('typing turns the microphone into send', (tester) async {
    await pumpComposer(tester);
    expect(mic(), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'hi');
    await tester.pump();
    expect(find.byTooltip('Send'), findsOneWidget);
    expect(mic(), findsNothing);
  });
}
