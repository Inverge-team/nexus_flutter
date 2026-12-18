import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nexus_flutter/nexus.dart';
import 'package:nexus_flutter/src/chat/chat_notifications.dart';
import 'package:nexus_flutter/src/http_client.dart';
import 'package:nexus_flutter/src/identity.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> _msg({String thread = 'lct_1', String type = 'livechat_message'}) => {
      'type': type,
      'thread_id': thread,
      'kind': 'group',
      'external_ref': 'order:91',
      'event_id': 'lce_9',
      'title': 'Order #91',
      'body': 'Sara: On my way',
      'cid': 'lc_$thread',
    };

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late List<MethodCall> native;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    native = [];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('nexus'), (call) async {
      native.add(call);
      return call.method == 'showNotification' ? true : null;
    });
    ChatNotifications.resetForTest();
  });

  test('one stable notification id per conversation', () {
    expect(ChatNotifications.notificationId('lct_abc'), ChatNotifications.notificationId('lct_abc'));
    expect(ChatNotifications.notificationId('lct_abc'), isNot(ChatNotifications.notificationId('lct_abd')));
    expect(ChatNotifications.notificationId('lct_abc'), inInclusiveRange(0, 0x7fffffff));
  });

  test('Android: a message posts the conversation\'s notification in the Messages channel', () async {
    await ChatNotifications.handle(_msg(), android: true);
    final show = native.singleWhere((c) => c.method == 'showNotification');
    final args = Map<String, dynamic>.from(show.arguments as Map);
    expect(args['id'], ChatNotifications.notificationId('lct_1'));
    expect(args['title'], 'Order #91');
    expect(args['body'], 'Sara: On my way');
    expect(args['channelId'], 'nexus_chat');
    expect(args['channelName'], 'Messages');
    expect(jsonDecode(args['payload'] as String)['thread_id'], 'lct_1');
  });

  test('no notification for the conversation on screen; opening it removes its notification', () async {
    ChatNotifications.setViewing('lct_1');
    await Future<void>.delayed(Duration.zero);
    expect(native.where((c) => c.method == 'pushAuthDismiss'), isNotEmpty, reason: 'viewing removes it');
    native.clear();
    await ChatNotifications.handle(_msg(), android: true);
    expect(native.where((c) => c.method == 'showNotification'), isEmpty);
    await ChatNotifications.handle(_msg(thread: 'lct_2'), android: true);
    expect(native.where((c) => c.method == 'showNotification'), hasLength(1), reason: 'another conversation still notifies');
  });

  test('read elsewhere: removed by id (Android) and by cid (iOS)', () async {
    await ChatNotifications.handle(_msg(type: 'livechat_read'), android: false);
    final d = native.singleWhere((c) => c.method == 'pushAuthDismiss');
    final args = Map<String, dynamic>.from(d.arguments as Map);
    expect(args['id'], ChatNotifications.notificationId('lct_1'));
    expect(args['cid'], 'lc_lct_1');
    expect(native.where((c) => c.method == 'showNotification'), isEmpty);
  });

  test('a tap before the app listens is queued, then delivered once', () {
    ChatNotifications.opened(_msg());
    final got = <NexusChatOpen>[];
    ChatNotifications.onOpen = got.add;
    expect(got, hasLength(1));
    expect(got.single.threadId, 'lct_1');
    expect(got.single.externalRef, 'order:91');
    expect(got.single.isSupport, isFalse);
    ChatNotifications.onOpen = got.add;
    expect(got, hasLength(1), reason: 'not delivered twice');
  });

  test('push: a chat tap goes to the chat handler, not the generic onOpened', () async {
    const cfg = NexusConfig(apiKey: 'k', baseUrl: 'https://api.test');
    final id = NexusIdentity();
    final push = NexusPush(NexusHttp(cfg, id, client: MockClient((r) async => http.Response('{}', 200))), id, cfg);
    var generic = 0;
    push.onOpened = (_) => generic++;
    final chat = <NexusChatOpen>[];
    ChatNotifications.onOpen = chat.add;
    await push.reportOpen(_msg());
    expect(chat, hasLength(1));
    expect(generic, 0);
    await push.reportOpen({'nexus_campaign_id': 'c1'});
    expect(generic, 1);
  });

  test('registering a push token hands it to Live Chat; a started chat links the phone', () async {
    const cfg = NexusConfig(apiKey: 'k', baseUrl: 'https://api.test');
    final id = NexusIdentity();
    final push = NexusPush(NexusHttp(cfg, id, client: MockClient((r) async => http.Response('{}', 200))), id, cfg);
    await push.registerToken('fcm_token_for_this_phone_123', platform: PushPlatform.android);
    expect(ChatNotifications.pushTarget, (token: 'fcm_token_for_this_phone_123', platform: 'android', provider: 'fcm'));

    final requests = <http.Request>[];
    final client = MockClient((r) async {
      requests.add(r);
      if (r.url.path.endsWith('/sync')) {
        return http.Response(jsonEncode({'user': {'id': 'lcu_1', 'name': 'Ada'}, 'threads': []}), 200, headers: {'content-type': 'application/json'});
      }
      if (r.url.path.endsWith('/me')) return http.Response(jsonEncode({'id': 'lcu_1'}), 200, headers: {'content-type': 'application/json'});
      return http.Response('{}', 200, headers: {'content-type': 'application/json'});
    });
    final chat = NexusChat(baseUrl: 'https://api.test', sessionToken: () async => 'lcs_t', client: client);
    await chat.start();
    await Future<void>.delayed(const Duration(milliseconds: 50));
    final link = requests.where((r) => r.url.path.endsWith('/me/devices')).toList();
    expect(link, hasLength(1));
    expect(jsonDecode(link.single.body), {'provider': 'fcm', 'platform': 'android', 'token': 'fcm_token_for_this_phone_123'});
    // A new token (FCM rotated it) is linked again.
    await push.registerToken('fcm_token_rotated_456789012', platform: PushPlatform.android);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(requests.where((r) => r.url.path.endsWith('/me/devices')), hasLength(2));
    chat.stop();
  });
}
