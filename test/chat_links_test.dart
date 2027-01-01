import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nexus_flutter/nexus.dart';
import 'package:nexus_flutter/src/chat/chat_links.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The same cases as the JS SDK (test/chat-links.test.mjs) and the console.
const cases = <(String, List<(String, String)>)>[
  ('see https://inverge.net/help.', [('https://inverge.net/help', 'https://inverge.net/help')]),
  ('www.example.com/a?b=1, thanks', [('www.example.com/a?b=1', 'https://www.example.com/a?b=1')]),
  ('go to inverge.net or shop.example.co.uk/x', [('inverge.net', 'https://inverge.net'), ('shop.example.co.uk/x', 'https://shop.example.co.uk/x')]),
  ('mail sara@example.com!', [('sara@example.com', 'mailto:sara@example.com')]),
  ('(see https://en.wikipedia.org/wiki/Foo_(bar))', [('https://en.wikipedia.org/wiki/Foo_(bar)', 'https://en.wikipedia.org/wiki/Foo_(bar)')]),
  ('javascript:alert(1) and data:text/html,x', []),
  ('https://user:pw@evil.com/ no', []),
  ('version 1.2.3, e.g. this, Mr.Smith, 3.14', []),
  ('سڵاو inverge.net/ku', [('inverge.net/ku', 'https://inverge.net/ku')]),
  ('HTTP://INVERGE.NET', [('HTTP://INVERGE.NET', 'http://inverge.net')]),
];

const _json = {'content-type': 'application/json'};

NexusChat _chat() => NexusChat(
      baseUrl: 'https://nexus.test',
      sessionToken: () async => 'lcs_t',
      client: MockClient((r) async {
        if (r.url.path.endsWith('/sync')) {
          return http.Response(jsonEncode({'user': {'id': 'lcu_me', 'kind': 'identified'}, 'threads': [{'id': 'lct_1', 'kind': 'direct', 'seq': 1, 'members': []}]}), 200, headers: _json);
        }
        if (r.url.path.endsWith('/events')) {
          return http.Response(
              jsonEncode({
                'seq': 1,
                'hasMore': false,
                'events': [
                  {'id': 'lce_1', 'threadId': 'lct_1', 'seq': 1, 'type': 'message', 'author': {'kind': 'user', 'id': 'lcu_sara', 'name': 'Sara'}, 'text': 'Track it at inverge.net/t/42 please', 'createdAt': '2027-01-01T09:00:00.000Z'},
                ],
              }),
              200,
              headers: _json);
        }
        return http.Response('{}', 200, headers: _json);
      }),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('com.llfbandit.record/messages'), (_) async => null);
  });

  test('links are found, safe, and punctuation stays text', () {
    for (final (text, want) in cases) {
      final got = [for (final p in chatLinkParts(text).where((p) => p.isLink)) (p.text, p.href.toString())];
      expect(got, want, reason: text);
      expect(chatLinkParts(text).map((p) => p.text).join(), text, reason: 'text kept whole');
    }
  });

  testWidgets('off by default: links are plain text', (tester) async {
    final chat = _chat();
    await tester.runAsync(chat.sync);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: NexusChatView(chat: chat, threadId: 'lct_1'))));
    await tester.pump();
    expect(find.byType(ChatLinkText), findsNothing);
    expect(find.text('Track it at inverge.net/t/42 please'), findsOneWidget);
    chat.stop();
  });

  testWidgets('clickableLinks: tapping the link opens it (onOpenLink)', (tester) async {
    final chat = _chat();
    await tester.runAsync(chat.sync);
    final opened = <Uri>[];
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: NexusChatView(chat: chat, threadId: 'lct_1', clickableLinks: true, onOpenLink: (u) async => opened.add(u)))));
    await tester.pump();
    expect(find.byType(ChatLinkText), findsOneWidget);
    await tester.tapOnText(find.textRange.ofSubstring('inverge.net/t/42'));
    await tester.pump();
    expect(opened.single.toString(), 'https://inverge.net/t/42');
    // Tapping the plain words opens nothing.
    await tester.tapOnText(find.textRange.ofSubstring('Track'));
    await tester.pump();
    expect(opened, hasLength(1));
    chat.stop();
  });
}
