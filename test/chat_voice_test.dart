import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nexus_flutter/nexus.dart';
import 'package:nexus_flutter/src/chat/voice_message.dart';

ChatFile _file({String kind = 'audio', String mime = 'audio/ogg', DateTime? expiresAt}) => ChatFile.fromJson({
      'id': 'lcf_1',
      'name': 'voice.ogg',
      'mime': mime,
      'size': 1200,
      'kind': kind,
      'url': '/partner/livechat/v1/files/lcf_1/1/sig/voice.ogg',
      if (expiresAt != null) 'expiresAt': expiresAt.toIso8601String(),
    });

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('audio files are voice messages; the link expiry is read', () {
    expect(_file().isAudio, isTrue);
    expect(_file(kind: 'document', mime: 'audio/mp4').isAudio, isTrue);
    expect(_file(kind: 'video', mime: 'video/mp4').isAudio, isFalse);
    final at = DateTime.utc(2027, 1, 1, 12);
    expect(_file(expiresAt: at).expiresAt, at);
  });

  test('every language has the voice texts', () {
    for (final l in NexusLocalizations.supportedLocales) {
      final s = NexusChatStrings.forLocale(l);
      for (final t in [s.recordVoice, s.recording, s.cancelRecording, s.send, s.voiceMessage, s.play, s.pause, s.micDenied, s.voiceNotSent, s.voiceUnavailable]) {
        expect(t?.trim(), isNotEmpty, reason: '${l.languageCode} misses a voice text');
      }
    }
    expect(NexusChatStrings.forLocale(const Locale('ar')).voiceMessage, 'رسالة صوتية');
  });

  testWidgets('strings an app builds itself still get the voice texts (no breaking change)', (tester) async {
    const custom = NexusChatStrings(
        chat: 'Chat', typing: 't', connecting: 'c', empty: 'e', hint: 'Ask your driver', sending: 's', sent: 'S', seen: 'seen', notSent: 'n', error: 'err', retry: 'r', call: 'call');
    final chat = NexusChat(baseUrl: 'https://nexus.test', sessionToken: () async => 'lcs_t', client: MockClient((r) async => http.Response('{}', 200)));
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: NexusChatView(chat: chat, threadId: 'support', strings: custom))));
    await tester.pump();
    expect(find.text('Ask your driver'), findsOneWidget); // the app's own text
    // Empty box → the microphone, labelled from the SDK's translations.
    expect(find.bySemanticsLabel('Record a voice message'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'hi');
    await tester.pump();
    expect(find.byTooltip('Send'), findsOneWidget); // typing turns it into send
    expect(find.bySemanticsLabel('Record a voice message'), findsNothing);
    chat.stop();
  });

  test('sendVoice uploads the recording, then queues a message with it', () async {
    final requests = <http.Request>[];
    final client = MockClient((r) async {
      requests.add(r);
      if (r.url.path.endsWith('/uploads')) return http.Response(jsonEncode({'id': 'lcf_9'}), 200, headers: {'content-type': 'application/json'});
      return http.Response('{}', 200, headers: {'content-type': 'application/json'});
    });
    final chat = NexusChat(baseUrl: 'https://nexus.test', sessionToken: () async => 'lcs_t', client: client);
    final bytes = Uint8List.fromList(List.generate(64, (i) => i));
    final p = await chat.sendVoice('support', bytes);
    final upload = requests.firstWhere((r) => r.url.path.endsWith('/uploads'));
    expect(upload.url.queryParameters['filename'], 'voice.m4a');
    expect(upload.bodyBytes, bytes);
    expect(upload.headers['authorization'], 'Bearer lcs_t');
    expect(p.fileIds, ['lcf_9']);
    expect(p.threadId, 'support');
    chat.stop();
  });

  test('sendVoice throws when the upload fails, so the screen can say so', () async {
    final chat = NexusChat(
      baseUrl: 'https://nexus.test',
      sessionToken: () async => 'lcs_t',
      client: MockClient((r) async => http.Response(jsonEncode({'error': {'message': 'That type of file can’t be sent.'}}), 400, headers: {'content-type': 'application/json'})),
    );
    await expectLater(chat.sendVoice('support', Uint8List(10)), throwsA(anything));
    expect(chat.pending('support'), isEmpty);
    chat.stop();
  });

  testWidgets('the player shows play and the length, and says when it cannot play', (tester) async {
    // A device that can't play this file: the player plugin refuses the source.
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(const MethodChannel('xyz.luan/audioplayers'), (call) async {
      if (call.method == 'setSourceUrl') throw PlatformException(code: 'unsupported', message: 'format not supported');
      return null;
    });
    messenger.setMockMethodCallHandler(const MethodChannel('xyz.luan/audioplayers.global'), (call) async => null);
    addTearDown(() {
      messenger.setMockMethodCallHandler(const MethodChannel('xyz.luan/audioplayers'), null);
      messenger.setMockMethodCallHandler(const MethodChannel('xyz.luan/audioplayers.global'), null);
    });
    final chat = NexusChat(baseUrl: 'https://nexus.test', sessionToken: () async => 'lcs_t', client: MockClient((r) async => http.Response('{}', 200)));
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: VoiceMessagePlayer(
          chat: chat,
          threadId: 'lct_1',
          eventId: 'lce_1',
          file: _file(),
          color: Colors.blue,
          trackColor: Colors.grey,
          playLabel: 'Play',
          pauseLabel: 'Pause',
          errorText: 'Could not play this voice message.',
        ),
      ),
    ));
    expect(find.byTooltip('Play'), findsOneWidget);
    expect(find.text('0:00'), findsOneWidget);
    // Playing fails; renewing the link can't help (the chat has no such message) → the error shows.
    await tester.tap(find.byTooltip('Play'));
    await tester.pumpAndSettle();
    expect(find.text('Could not play this voice message.'), findsOneWidget);
    chat.stop();
  });
}
