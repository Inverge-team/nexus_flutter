import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nexus_flutter/nexus.dart';
import 'package:nexus_flutter/src/chat/chat_composer.dart';
import 'package:nexus_flutter/src/chat/chat_files.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _json = {'content-type': 'application/json'};

Map<String, Object?> _fileJson(String id, String name, String mime, String kind, {int size = 2048}) => {
  'id': id,
  'name': name,
  'mime': mime,
  'size': size,
  'kind': kind,
  'url': '/partner/livechat/v1/files/$id/9999999999/sig/$name',
  'expiresAt': DateTime.now().add(const Duration(hours: 1)).toUtc().toIso8601String(),
};

/// A server with one conversation holding a message with a picture and a PDF.
MockClient _server({List<http.Request>? log}) => MockClient((r) async {
  log?.add(r);
  return _respond(r);
});

Future<http.Response> _respond(http.Request r) async {
  final path = r.url.path;
  if (path.endsWith('/sync')) {
    return http.Response(
      jsonEncode({
        'user': {'id': 'lcu_me', 'kind': 'identified'},
        'threads': [
          {'id': 'lct_1', 'kind': 'direct', 'seq': 1, 'members': []},
        ],
      }),
      200,
      headers: _json,
    );
  }
  if (path.endsWith('/threads/lct_1/events')) {
    return http.Response(
      jsonEncode({
        'seq': 1,
        'hasMore': false,
        'events': [
          {
            'id': 'lce_1',
            'threadId': 'lct_1',
            'seq': 1,
            'type': 'message',
            'author': {'kind': 'user', 'id': 'lcu_other', 'name': 'Sara'},
            'text': 'Here you go',
            'data': {
              'files': [_fileJson('lcf_img', 'receipt.png', 'image/png', 'image'), _fileJson('lcf_pdf', 'invoice.pdf', 'application/pdf', 'document', size: 3 * 1024 * 1024)],
            },
            'createdAt': DateTime.now().toUtc().toIso8601String(),
          },
        ],
      }),
      200,
      headers: _json,
    );
  }
  if (path.endsWith('/uploads')) {
    final name = r.url.queryParameters['filename']!;
    return http.Response(jsonEncode({'id': 'lcf_${name.hashCode.abs()}', 'name': name, 'mime': 'application/pdf', 'size': r.bodyBytes.length, 'kind': 'document'}), 201, headers: _json);
  }
  return http.Response('{}', 200, headers: _json);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('file kinds: pictures shown in place are the browser-safe ones', () {
    ChatFile f(String mime, String kind) => ChatFile(id: 'lcf_1', name: 'x', mime: mime, size: 1, kind: kind);
    expect(f('image/png', 'image').isImage, isTrue);
    expect(f('image/webp', 'image').isImage, isTrue);
    expect(f('image/heic', 'image').isImage, isFalse); // opens like a file
    expect(f('video/mp4', 'video').isVideo, isTrue);
    expect(f('application/pdf', 'document').isImage, isFalse);
    expect(formatChatFileSize(3 * 1024 * 1024), '3.0 MB');
    expect(formatChatFileSize(2048), '2 KB');
    expect(formatChatFileSize(12), '12 B');
  });

  test('sendFiles uploads every file, then queues ONE message with all of them and the caption', () async {
    final log = <http.Request>[];
    final chat = NexusChat(
      baseUrl: 'https://nexus.test',
      sessionToken: () async => 'lcs_t',
      client: _server(log: log),
    );
    final p = await chat.sendFiles('lct_1', [
      ChatAttachment(Uint8List.fromList(List.filled(100, 1)), 'a.pdf'),
      ChatAttachment(Uint8List.fromList(List.filled(50, 2)), 'b.pdf'),
    ], caption: '  Both invoices ');
    final uploads = log.where((r) => r.url.path.endsWith('/uploads')).toList();
    expect(uploads.map((r) => r.url.queryParameters['filename']), ['a.pdf', 'b.pdf']);
    expect(uploads.first.headers['content-type'], 'application/octet-stream');
    expect(p.fileIds, hasLength(2));
    expect(p.files.map((f) => f.name), ['a.pdf', 'b.pdf']);
    expect(p.text, 'Both invoices');
    expect(chat.pending('lct_1').single.clientId, p.clientId);
    // The wire body the outbox sends is built from these (flushing needs a started chat).
    expect(p.toJson()['fileIds'], p.fileIds);
    chat.stop();
  });

  test('the pending message keeps its file names across a restart (persisted outbox)', () {
    final p = PendingMessage(
      clientId: 'c1',
      threadId: 'lct_1',
      fileIds: ['lcf_1'],
      files: [const ChatFile(id: 'lcf_1', name: 'plan.docx', mime: 'application/vnd.openxmlformats-officedocument.wordprocessingml.document', size: 10, kind: 'document')],
      createdAt: DateTime.utc(2027),
    );
    final back = PendingMessage.fromJson(jsonDecode(jsonEncode(p.toJson())) as Map<String, dynamic>);
    expect(back.files.single.name, 'plan.docx');
    expect(back.fileIds, ['lcf_1']);
    // Old persisted entries (no `files`) still load.
    expect(
      PendingMessage.fromJson({
        'clientId': 'c',
        'threadId': 't',
        'fileIds': ['lcf_2'],
        'createdAt': '2027-01-01T00:00:00Z',
      }).files,
      isEmpty,
    );
  });

  test('too large / too many / empty are refused before anything is uploaded', () async {
    final log = <http.Request>[];
    final chat = NexusChat(
      baseUrl: 'https://nexus.test',
      sessionToken: () async => 'lcs_t',
      client: _server(log: log),
    );
    await expectLater(chat.sendFile('lct_1', Uint8List(NexusChat.maxFileBytes + 1), 'big.mp4'), throwsA(isA<ChatException>().having((e) => e.code, 'code', 'file_too_large')));
    await expectLater(chat.sendFiles('lct_1', List.generate(11, (i) => ChatAttachment(Uint8List(1), '$i.txt'))), throwsA(isA<ChatException>().having((e) => e.code, 'code', 'too_many_files')));
    await expectLater(chat.sendFile('lct_1', Uint8List(0), 'empty.txt'), throwsA(isA<ChatException>()));
    expect(log.where((r) => r.url.path.endsWith('/uploads')), isEmpty);
    expect(chat.pending('lct_1'), isEmpty);
    chat.stop();
  });

  test('a refused upload sends nothing', () async {
    final chat = NexusChat(
      baseUrl: 'https://nexus.test',
      sessionToken: () async => 'lcs_t',
      client: MockClient(
        (r) async => http.Response(
          jsonEncode({
            'error': {'message': 'That type of file can’t be sent.'},
          }),
          400,
          headers: _json,
        ),
      ),
    );
    await expectLater(chat.sendFile('lct_1', Uint8List(10), 'x.exe'), throwsA(isA<ChatException>().having((e) => e.status, 'status', 400)));
    expect(chat.pending('lct_1'), isEmpty);
    chat.stop();
  });

  test('fileLink reuses a valid link and downloadFile fetches it', () async {
    final log = <http.Request>[];
    final chat = NexusChat(
      baseUrl: 'https://nexus.test',
      sessionToken: () async => 'lcs_t',
      client: MockClient((r) async {
        log.add(r);
        if (r.url.path.contains('/files/')) return http.Response.bytes([1, 2, 3], 200);
        return _respond(r);
      }),
    );
    await chat.sync();
    final m = chat.messages('lct_1').single;
    final pdf = m.files.last;
    expect(await chat.fileLink('lct_1', m.id, pdf), 'https://nexus.test${pdf.url}');
    expect(await chat.downloadFile('lct_1', m.id, pdf), [1, 2, 3]);
    chat.stop();
  });

  testWidgets('a message shows its picture in place and its document as a tile that opens', (tester) async {
    final chat = NexusChat(baseUrl: 'https://nexus.test', sessionToken: () async => 'lcs_t', client: _server());
    await tester.runAsync(chat.sync);
    final opened = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: NexusChatView(chat: chat, threadId: 'lct_1', onOpenFile: (f, url) async => opened.add('${f.name} $url')),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Here you go'), findsOneWidget);
    expect(find.byType(ChatImageAttachment), findsOneWidget);
    expect(find.text('invoice.pdf'), findsOneWidget);
    expect(find.text('3.0 MB'), findsOneWidget);
    expect(find.textContaining('📎'), findsNothing); // no more plain-text file lines
    await tester.tap(find.text('invoice.pdf'));
    await tester.pump();
    await tester.pump();
    expect(opened.single, startsWith('invoice.pdf https://nexus.test/partner/livechat/v1/files/lcf_pdf/'));
    chat.stop();
  });

  testWidgets('allowFiles: false hides the attach button', (tester) async {
    final chat = NexusChat(baseUrl: 'https://nexus.test', sessionToken: () async => 'lcs_t', client: _server());
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: NexusChatView(chat: chat, threadId: 'lct_1'),
        ),
      ),
    );
    await tester.pump();
    expect(find.byTooltip('Attach a file'), findsOneWidget);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: NexusChatView(key: UniqueKey(), chat: chat, threadId: 'lct_1', allowFiles: false),
        ),
      ),
    );
    await tester.pump();
    expect(find.byTooltip('Attach a file'), findsNothing);
    chat.stop();
  });

  Widget composer({required Future<PickedFiles?> Function({required bool media}) pick, required Future<void> Function(List<ChatAttachment>) onSend}) => MaterialApp(
    home: Scaffold(
      body: Align(
        alignment: Alignment.bottomCenter,
        child: ChatComposer(
          controller: TextEditingController(),
          enabled: true,
          style: const ChatComposerStyle(primary: Colors.blue, onPrimary: Colors.white, surface: Colors.black12, text: Colors.black, muted: Colors.grey, error: Colors.red),
          texts: const ChatComposerTexts(
            hint: 'Message',
            send: 'Send',
            recordVoice: 'Record',
            slideToCancel: 'Slide',
            holdToRecord: 'Hold',
            pauseRecording: 'Pause',
            resumeRecording: 'Resume',
            deleteRecording: 'Delete',
            micDenied: 'Mic',
            voiceNotSent: 'Voice failed',
            attach: 'Attach',
            attachMedia: 'Photo or video',
            attachFile: 'File',
            fileTooLarge: 'Too large',
            tooManyFiles: 'Too many',
            fileRefused: 'Refused',
            fileNotSent: 'Failed',
          ),
          onChanged: (_) {},
          onSendText: () {},
          onSendVoice: (_) async {},
          onSendFiles: onSend,
          pickFiles: pick,
        ),
      ),
    ),
  );

  testWidgets('attach → gallery → the picked files are sent; a too-large one is reported', (tester) async {
    bool? askedMedia;
    List<ChatAttachment>? sent;
    await tester.pumpWidget(
      composer(
        pick: ({required media}) async {
          askedMedia = media;
          return PickedFiles([ChatAttachment(Uint8List(3), 'a.jpg')], tooLarge: 1);
        },
        onSend: (files) async => sent = files,
      ),
    );
    await tester.tap(find.byTooltip('Attach'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Photo or video'));
    await tester.pumpAndSettle();
    expect(askedMedia, isTrue);
    expect(sent!.single.name, 'a.jpg');
    expect(find.text('Too large'), findsOneWidget);
  });

  testWidgets('a file the server refuses says so; a network failure says it was not sent', (tester) async {
    Object failure = ChatException('That type of file can’t be sent.', 400);
    await tester.pumpWidget(composer(pick: ({required media}) async => PickedFiles([ChatAttachment(Uint8List(3), 'a.bin')]), onSend: (_) async => throw failure));
    Future<void> attachFile() async {
      await tester.tap(find.byTooltip('Attach'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('File'));
      await tester.pumpAndSettle();
    }

    await attachFile();
    expect(find.text('Refused'), findsOneWidget);
    failure = ChatException('offline', 0);
    await attachFile();
    expect(find.text('Failed'), findsOneWidget);
  });
}
