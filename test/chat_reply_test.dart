import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nexus_flutter/nexus.dart';
import 'package:nexus_flutter/src/chat/chat_reply.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _json = {'content-type': 'application/json'};

Map<String, Object?> _msg(String id, int seq, String text, {String author = 'lcu_sara', String name = 'Sara', Map<String, Object?>? data}) => {
      'id': id,
      'threadId': 'lct_1',
      'seq': seq,
      'type': 'message',
      'author': {'kind': 'user', 'id': author, 'name': name},
      'text': text,
      'data': data,
      'createdAt': '2027-01-01T09:0$seq:00.000Z',
    };

/// Sara wrote "Order is ready" (seq 2); I replied to it (seq 3); a reply (seq 4)
/// quotes an OLD message (seq 1) that isn't loaded.
class _Server {
  final requests = <http.Request>[];
  late final client = MockClient((r) async {
    requests.add(r);
    final path = r.url.path;
    if (path.endsWith('/sync')) {
      return http.Response(
          jsonEncode({
            'user': {'id': 'lcu_me', 'kind': 'identified', 'name': 'Me'},
            'threads': [
              {'id': 'lct_1', 'kind': 'direct', 'seq': 4, 'members': []},
            ],
          }),
          200,
          headers: _json);
    }
    if (path.endsWith('/threads/lct_1/events')) {
      final after = r.url.queryParameters['after'];
      if (after == '0') {
        return http.Response(jsonEncode({'seq': 4, 'hasMore': true, 'events': [_msg('lce_old', 1, 'Where is my order?', author: 'lcu_me', name: 'Me')]}), 200, headers: _json);
      }
      return http.Response(
          jsonEncode({
            'seq': 4,
            'hasMore': true,
            'events': [
              _msg('lce_2', 2, 'Order is ready'),
              _msg('lce_3', 3, 'Great, thanks!', author: 'lcu_me', name: 'Me', data: {'replyTo': 'lce_2', 'replyToSeq': 2}),
              _msg('lce_4', 4, 'As I said', data: {'replyTo': 'lce_old', 'replyToSeq': 1}),
            ],
          }),
          200,
          headers: _json);
    }
    return http.Response('{}', 200, headers: _json);
  });

  NexusChat chat() => NexusChat(baseUrl: 'https://nexus.test', sessionToken: () async => 'lcs_t', client: client);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('com.llfbandit.record/messages'), (_) async => null);
  });

  const t = ChatQuoteTexts(you: 'You', someone: 'Someone', photo: 'Photo', voiceMessage: 'Voice message', video: 'Video', messageDeleted: 'This message was deleted', unavailable: 'Message not available');

  test('quote content: text, picture, voice, file, deleted, missing', () {
    ChatEvent m(Map<String, Object?> data, {String? text, String? deletedAt}) => ChatEvent.fromJson({
          ..._msg('lce_x', 1, text ?? ''),
          'text': text,
          'data': data,
          'deletedAt': ?deletedAt,
        });
    Map<String, Object?> file(String mime, String kind, String name) => {'id': 'lcf_1', 'name': name, 'mime': mime, 'size': 1, 'kind': kind};
    expect(quoteContentOf(m({}, text: 'Hi  there\n!'), t).text, 'Hi there !');
    final pic = quoteContentOf(m({'files': [file('image/png', 'image', 'a.png')]}), t);
    expect(pic.text, 'Photo');
    expect(pic.image, isNotNull);
    expect(quoteContentOf(m({'files': [file('audio/mp4', 'audio', 'voice.m4a')]}), t).text, 'Voice message');
    expect(quoteContentOf(m({'files': [file('application/pdf', 'document', 'invoice.pdf')]}), t).text, 'invoice.pdf');
    expect(quoteContentOf(m({}, text: 'x', deletedAt: '2027-01-01T00:00:00Z'), t).text, 'This message was deleted');
    expect(quoteContentOf(null, t).text, 'Message not available');
    expect(quoteAuthorOf(m({}), 'lcu_sara', t), 'You');
    expect(quoteAuthorOf(m({}), 'lcu_me', t), 'Sara');
  });

  test('replyTo / replyToSeq are read; loadQuoted fetches an unloaded original once, outside the message list', () async {
    final s = _Server();
    final chat = s.chat();
    await chat.sync();
    final reply = chat.messages('lct_1').firstWhere((m) => m.id == 'lce_4');
    expect(reply.replyTo, 'lce_old');
    expect(reply.replyToSeq, 1);
    expect(chat.message('lct_1', 'lce_old'), isNull);
    final got = await Future.wait([chat.loadQuoted('lct_1', 'lce_old', 1), chat.loadQuoted('lct_1', 'lce_old', 1)]);
    expect(got.map((e) => e?.text), ['Where is my order?', 'Where is my order?']);
    expect(s.requests.where((r) => r.url.queryParameters['after'] == '0'), hasLength(1), reason: 'one fetch for both');
    expect(chat.message('lct_1', 'lce_old')?.text, 'Where is my order?');
    expect(chat.messages('lct_1').map((m) => m.id), isNot(contains('lce_old')), reason: 'kept aside, not shown out of place');
    chat.stop();
  });

  test('send / sendVoice carry replyTo', () async {
    final chat = _Server().chat();
    final p = chat.send('lct_1', text: 'ok', replyTo: 'lce_2');
    expect(p.replyTo, 'lce_2');
    expect(p.toJson()['replyTo'], 'lce_2');
    chat.stop();
  });

  testWidgets('replies show the quote; an unloaded original is fetched and shown', (tester) async {
    final s = _Server();
    final chat = s.chat();
    await tester.runAsync(chat.sync);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: NexusChatView(chat: chat, threadId: 'lct_1'))));
    await tester.pump();
    final quotes = find.byType(ChatQuote);
    expect(quotes, findsNWidgets(2));
    // (The list is reversed: the newest message's quote comes first.)
    // My reply quotes Sara's message.
    expect(find.descendant(of: quotes.last, matching: find.text('Sara')), findsOneWidget);
    expect(find.descendant(of: quotes.last, matching: find.text('Order is ready')), findsOneWidget);
    // The other quotes an old message: fetched by its position, then shown.
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
    await tester.pump();
    expect(find.descendant(of: find.byType(ChatQuote).first, matching: find.text('Where is my order?')), findsOneWidget);
    expect(find.descendant(of: find.byType(ChatQuote).first, matching: find.text('You')), findsOneWidget);
    chat.stop();
  });

  testWidgets('swipe a message to reply: preview above the box, × cancels, sending quotes it', (tester) async {
    final chat = _Server().chat();
    await tester.runAsync(chat.sync);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: NexusChatView(chat: chat, threadId: 'lct_1'))));
    await tester.pump();

    // Too short a swipe does nothing.
    await tester.drag(find.text('As I said'), const Offset(30, 0));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Cancel reply'), findsNothing);

    await tester.drag(find.text('As I said'), const Offset(120, 0));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Cancel reply'), findsOneWidget);
    final preview = find.ancestor(of: find.byTooltip('Cancel reply'), matching: find.byType(ChatQuote));
    expect(find.descendant(of: preview, matching: find.text('Sara')), findsOneWidget);
    expect(find.descendant(of: preview, matching: find.text('As I said')), findsOneWidget);

    await tester.tap(find.byTooltip('Cancel reply'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Cancel reply'), findsNothing);

    await tester.drag(find.text('Order is ready').last, const Offset(120, 0));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'On my way');
    await tester.pump();
    await tester.tap(find.byTooltip('Send'));
    await tester.pumpAndSettle();
    expect(chat.pending('lct_1').single.replyTo, 'lce_2');
    expect(find.byTooltip('Cancel reply'), findsNothing);
    chat.stop();
  });

  testWidgets('in Arabic the swipe goes the other way (towards the end of the line)', (tester) async {
    final chat = _Server().chat();
    await tester.runAsync(chat.sync);
    await tester.pumpWidget(MaterialApp(
      home: Directionality(textDirection: TextDirection.rtl, child: Scaffold(body: NexusChatView(chat: chat, threadId: 'lct_1'))),
    ));
    await tester.pump();
    await tester.drag(find.text('As I said'), const Offset(120, 0));
    await tester.pumpAndSettle();
    expect(find.byType(ChatQuote), findsNWidgets(2), reason: 'rightwards does nothing in RTL');
    await tester.drag(find.text('As I said'), const Offset(-120, 0));
    await tester.pumpAndSettle();
    expect(find.byType(ChatQuote), findsNWidgets(3));
    chat.stop();
  });

  testWidgets('tapping a quote jumps to the original and flashes it', (tester) async {
    final chat = _Server().chat();
    await tester.runAsync(chat.sync);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: NexusChatView(chat: chat, threadId: 'lct_1'))));
    await tester.pump();
    Color rowColor(String text) => (tester.widget<AnimatedContainer>(find.ancestor(of: find.text(text).last, matching: find.byType(AnimatedContainer)).first).decoration as BoxDecoration?)?.color ?? Colors.transparent;
    expect(rowColor('Order is ready').a, 0);
    await tester.tap(find.descendant(of: find.byType(ChatQuote).last, matching: find.text('Order is ready')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(rowColor('Order is ready').a, greaterThan(0), reason: 'flashing');
    await tester.pump(const Duration(milliseconds: 1500));
    await tester.pumpAndSettle();
    expect(rowColor('Order is ready').a, 0, reason: 'flash over');
    chat.stop();
  });

  testWidgets('hold → Reply in the menu starts a reply', (tester) async {
    final chat = _Server().chat();
    await tester.runAsync(chat.sync);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: NexusChatView(chat: chat, threadId: 'lct_1'))));
    await tester.pump();
    await tester.longPress(find.text('As I said'));
    await tester.pumpAndSettle();
    expect(find.text('Reply'), findsOneWidget);
    await tester.tap(find.text('Reply'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Cancel reply'), findsOneWidget);
    chat.stop();
  });

  test('every language has the reply texts', () {
    for (final l in NexusLocalizations.supportedLocales) {
      final s = NexusChatStrings.forLocale(l);
      for (final x in [s.reply, s.cancelReply, s.messageDeleted, s.video, s.quoteUnavailable]) {
        expect(x?.trim(), isNotEmpty, reason: '${l.languageCode} misses a reply text');
      }
    }
  });
}
