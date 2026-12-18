// The version the SDK reports to the backend (`sdkVersion`) is the package's
// own — `dart run tool/release.dart` bumps both; this catches a hand edit.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nexus_flutter/src/push_auth/push_auth_service.dart' show nexusFlutterVersion;

void main() {
  test('nexusFlutterVersion matches pubspec.yaml', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    final version = RegExp(r'^version:\s*(\S+)', multiLine: true).firstMatch(pubspec)!.group(1);
    expect(nexusFlutterVersion, version);
  });

  test('the newest CHANGELOG section is Unreleased or this version', () {
    final first = File('CHANGELOG.md').readAsLinesSync().firstWhere((l) => l.startsWith('## '));
    expect(first, anyOf('## Unreleased', '## $nexusFlutterVersion'));
  });
}
