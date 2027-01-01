import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nexus_flutter/nexus.dart';
import 'package:nexus_flutter/src/chat/chat_reactions.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _json = {'content-type': 'application/json'};

Map<String, Object?> _reaction(String emoji, String kind, String? id, String? name) => {
      'emoji': emoji,
      'author': {'kind': kind, 'id': id, 'name': name},
      'at': '2027-01-01T10:00:00.000Z',
    };

/// One conversation with one message from Sara that already has two reactions.
class _Server {
  final requests = <http.Request>[];
  int status = 200;
  List<Map<String, Object?>> later = [];

  late final client = MockClient((r) async {
    requests.add(r);
    final path = r.url.path;
    if (path.endsWith('/sync')) {
      return http.Response(
          jsonEncode({
            'user': {'id': 'lcu_me', 'kind': 'identified', 'name': 'Me'},
            'threads': [
              {'id': 'lct_1', 'kind': 'group', 'seq': 1, 'members': []},
            ],
          }),
          200,
          headers: _json);
    }
    if (path.endsWith('/threads/lct_1/events')) {
      final after = r.url.queryParameters['after'];
      return http.Response(
          jsonEncode({
            'seq': 1 + later.length,
            'hasMore': false,
            'events': after != null
                ? later
                : [
                    {
                      'id': 'lce_1',
                      'threadId': 'lct_1',
                      'seq': 1,
                      'type': 'message',
                      'author': {'kind': 'user', 'id': 'lcu_sara', 'name': 'Sara'},
                      'text': 'Order is ready',
                      'data': {
                        'reactions': [
                          _reaction('👍', 'user', 'lcu_omar', 'Omar'),
                          _reaction('❤️', 'agent', null, 'Lana'),
                        ],
                      },
                      'createdAt': '2027-01-01T09:00:00.000Z',
                    },
                  ],
          }),
          200,
          headers: _json);
    }
    if (path.endsWith('/reaction')) {
      if (status != 200) return http.Response(jsonEncode({'error': {'message': 'nope'}}), status, headers: _json);
      final emoji = r.method == 'PUT' ? (jsonDecode(r.body) as Map)['emoji'] as String : null;
      return http.Response(
          jsonEncode({
            'ok': true,
            'reactions': [
              _reaction('👍', 'user', 'lcu_omar', 'Omar'),
              _reaction('❤️', 'agent', null, 'Lana'),
              if (emoji != null) _reaction(emoji, 'user', 'lcu_me', 'Me'),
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
    // The composer's voice recorder (not used here).
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('com.llfbandit.record/messages'), (_) async => null);
  });

  test('reactions are read from the message; grouped most-used first', () async {
    final s = _Server();
    final chat = s.chat();
    await chat.sync();
    final m = chat.messages('lct_1').single;
    expect(m.reactions.map((r) => r.emoji), ['👍', '❤️']);
    expect(m.reactions.last.key, 'team'); // the team reacts as one
    expect(m.reactionOf('lcu_omar'), '👍');
    final g = groupReactions([
      const ChatReaction(emoji: '❤️', authorKind: 'user', authorId: 'a'),
      const ChatReaction(emoji: '👍', authorKind: 'user', authorId: 'b'),
      const ChatReaction(emoji: '👍', authorKind: 'user', authorId: 'c'),
    ]);
    expect(g.map((e) => '${e.key}${e.value}'), ['👍2', '❤️1']);
    chat.stop();
  });

  test('react: shown at once, sent with PUT; null takes it back with DELETE', () async {
    final s = _Server();
    final chat = s.chat();
    await chat.sync();
    final sent = chat.react('lct_1', 'lce_1', '😂');
    expect(chat.messages('lct_1').single.reactionOf('lcu_me'), '😂'); // before the server answered
    await sent;
    final put = s.requests.lastWhere((r) => r.url.path.endsWith('/reaction'));
    expect(put.method, 'PUT');
    expect(put.url.path, '/partner/livechat/v1/threads/lct_1/messages/lce_1/reaction');
    expect(jsonDecode(put.body), {'emoji': '😂'});
    expect(chat.messages('lct_1').single.reactions, hasLength(3));

    await chat.react('lct_1', 'lce_1', null);
    expect(s.requests.last.method, 'DELETE');
    expect(chat.messages('lct_1').single.reactionOf('lcu_me'), isNull);
    chat.stop();
  });

  test('a refused reaction is undone and reported', () async {
    final s = _Server()..status = 400;
    final chat = s.chat();
    await chat.sync();
    await expectLater(chat.react('lct_1', 'lce_1', '🔥'), throwsA(isA<ChatException>()));
    expect(chat.messages('lct_1').single.reactionOf('lcu_me'), isNull);
    expect(chat.messages('lct_1').single.reactions, hasLength(2));
    chat.stop();
  });

  test('reaction events from others apply by author: a new one replaces theirs, null removes it', () async {
    final s = _Server()
      ..later = [
        {
          'id': 'lce_2',
          'threadId': 'lct_1',
          'seq': 2,
          'type': 'reaction',
          'author': {'kind': 'user', 'id': 'lcu_omar', 'name': 'Omar'},
          'data': {'target': 'lce_1', 'emoji': '🎉'},
          'createdAt': '2027-01-01T11:00:00.000Z',
        },
        {
          'id': 'lce_3',
          'threadId': 'lct_1',
          'seq': 3,
          'type': 'reaction',
          'author': {'kind': 'agent', 'id': null, 'name': 'Lana'},
          'data': {'target': 'lce_1', 'emoji': null},
          'createdAt': '2027-01-01T11:01:00.000Z',
        },
      ];
    final chat = s.chat();
    await chat.sync(); // loads the message, then catches up on the reaction events
    final m = chat.messages('lct_1').single;
    expect(m.reactions.map((r) => '${r.key}:${r.emoji}'), ['lcu_omar:🎉']);
    // Reaction events are not messages.
    expect(chat.messages('lct_1'), hasLength(1));
    chat.stop();
  });

  testWidgets('the pill shows the emoji and the count; tapping lists who reacted', (tester) async {
    final s = _Server();
    final chat = s.chat();
    await tester.runAsync(chat.sync);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: NexusChatView(chat: chat, threadId: 'lct_1'))));
    await tester.pump();
    final pill = find.byType(ChatReactionPill);
    expect(pill, findsOneWidget);
    expect(find.descendant(of: pill, matching: find.text('2')), findsOneWidget);
    await tester.tap(pill);
    await tester.pumpAndSettle();
    expect(find.text('Reactions'), findsOneWidget);
    expect(find.text('All 2'), findsOneWidget);
    expect(find.text('Omar'), findsOneWidget);
    expect(find.text('Lana'), findsOneWidget);
    chat.stop();
  });

  testWidgets('holding a message opens the quick reactions; a tap reacts; + opens every emoji', (tester) async {
    final s = _Server();
    final chat = s.chat();
    await tester.runAsync(chat.sync);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: NexusChatView(chat: chat, threadId: 'lct_1'))));
    await tester.pump();

    await tester.longPress(find.text('Order is ready'));
    await tester.pumpAndSettle();
    for (final e in chatQuickReactions) {
      expect(find.text(e), findsWidgets);
    }
    expect(find.text('Copy'), findsOneWidget);
    expect(find.byTooltip('More reactions'), findsOneWidget);

    await tester.tap(find.descendant(of: find.byType(Stack).last, matching: find.text('😂')).last);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pumpAndSettle();
    expect(s.requests.where((r) => r.url.path.endsWith('/reaction')).single.method, 'PUT');
    expect(chat.messages('lct_1').single.reactionOf('lcu_me'), '😂');

    // Holding again: my reaction is highlighted; tapping it takes it back.
    await tester.longPress(find.text('Order is ready'));
    await tester.pumpAndSettle();
    final selected = find.byWidgetPredicate((w) => w is Semantics && w.properties.label == '😂' && w.properties.selected == true);
    expect(selected, findsOneWidget);
    await tester.tap(selected);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pumpAndSettle();
    expect(s.requests.where((r) => r.url.path.endsWith('/reaction')).last.method, 'DELETE');

    // + → the full picker (searchable, in the app's language).
    await tester.longPress(find.text('Order is ready'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('More reactions'));
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsOneWidget);
    chat.stop();
  });

  test('every language has the reaction texts', () {
    for (final l in NexusLocalizations.supportedLocales) {
      final s = NexusChatStrings.forLocale(l);
      for (final t in [s.react, s.moreReactions, s.reactions, s.reactionsAll, s.you, s.tapToRemove, s.someone, s.reactionFailed, s.copy, s.copied, s.searchEmoji, s.noRecentEmoji]) {
        expect(t?.trim(), isNotEmpty, reason: '${l.languageCode} misses a reaction text');
      }
    }
  });
}
