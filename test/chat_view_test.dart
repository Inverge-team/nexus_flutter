import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexus_flutter/nexus.dart';

void main() {
  testWidgets('a ticket error shows the reason and a retry that asks again', (tester) async {
    var calls = 0;
    await tester.pumpWidget(MaterialApp(
      home: NexusChatScreen.ticket(
        baseUrl: 'https://nexus.test',
        title: 'Omar',
        ticket: () async {
          calls++;
          throw StateError('no pilot');
        },
        errorText: (e) => 'A pilot has not been assigned yet.',
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Omar'), findsOneWidget);
    expect(find.textContaining('A pilot has not been assigned yet.'), findsOneWidget);
    expect(calls, 1);
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(calls, 2);
  });

  testWidgets('strings follow the app locale, including Kurdish', (tester) async {
    Future<String> chatWordFor(String lang) async {
      late String word;
      await tester.pumpWidget(Localizations(
        locale: Locale(lang),
        delegates: const [DefaultWidgetsLocalizations.delegate],
        child: Builder(builder: (context) {
          word = NexusChatStrings.of(context).chat;
          return const SizedBox();
        }),
      ));
      return word;
    }

    expect(await chatWordFor('ar'), 'المحادثة');
    expect(await chatWordFor('ckb'), 'گفتوگۆ');
    expect(await chatWordFor('fa'), 'گفتگو');
    expect(await chatWordFor('de'), 'Chat');
    expect(await chatWordFor('ku'), 'گفتوگۆ');
  });

  test('every language file has every text (no English left behind)', () {
    for (final l in NexusLocalizations.supportedLocales) {
      final s = NexusChatStrings.forLocale(l);
      for (final t in [s.chat, s.typing, s.connecting, s.empty, s.hint, s.sending, s.sent, s.seen, s.notSent, s.error, s.retry, s.call]) {
        expect(t.trim(), isNotEmpty, reason: '${l.languageCode} has an empty text');
      }
    }
    expect(NexusLocalizations.supportedLocales.map((l) => l.languageCode), containsAll(['en', 'ar', 'ckb', 'fa']));
  });

  test('copyWith overrides one text and keeps the rest', () {
    final s = NexusChatStrings.forLocale(const Locale('en')).copyWith(hint: 'Ask your driver…');
    expect(s.hint, 'Ask your driver…');
    expect(s.retry, 'Retry');
  });

  testWidgets('onCall puts a call button in the app bar', (tester) async {
    var called = 0;
    await tester.pumpWidget(MaterialApp(
      home: NexusChatScreen.ticket(baseUrl: 'https://nexus.test', ticket: () async => throw StateError('x'), onCall: () => called++),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Call'));
    expect(called, 1);
  });

  testWidgets('no onCall, no call button', (tester) async {
    await tester.pumpWidget(MaterialApp(home: NexusChatScreen.ticket(baseUrl: 'https://nexus.test', ticket: () async => throw StateError('x'))));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Call'), findsNothing);
  });

  test('a ticket reads the Banzeeni / server shape', () {
    final t = NexusChatTicket.fromJson({'thread_id': 'lct_1', 'session_token': 'lcs_x', 'peer_name': 'Omar'});
    expect(t.threadId, 'lct_1');
    expect(t.sessionToken, 'lcs_x');
    expect(t.title, 'Omar');
  });
}
