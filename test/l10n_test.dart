// The SDK never hard-codes a text a person reads: every one lives in
// lib/l10n/nexus_<lang>.arb (see lib/l10n/README.md). These checks keep it so.
// A literal nobody reads (crash report, product name) is marked on its line:
//   `// l10n-ignore: <why>`
import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexus_flutter/nexus.dart';

Map<String, dynamic> _arb(String lang) => jsonDecode(File('lib/l10n/nexus_$lang.arb').readAsStringSync()) as Map<String, dynamic>;

Iterable<File> _sources(String dir, String ext) =>
    Directory(dir).listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith(ext));

void main() {
  final en = _arb('en');
  final keys = en.keys.where((k) => !k.startsWith('@')).toSet();
  final langs = NexusLocalizations.supportedLocales.map((l) => l.languageCode).toList();

  test('every language has every text, and nothing extra', () {
    for (final lang in langs.where((l) => l != 'en')) {
      final other = _arb(lang).keys.where((k) => !k.startsWith('@')).toSet();
      expect(keys.difference(other), isEmpty, reason: '$lang is missing texts');
      expect(other.difference(keys), isEmpty, reason: '$lang has texts the template does not');
      for (final k in other) {
        expect((_arb(lang)[k] as String).trim(), isNotEmpty, reason: '$lang.$k is empty');
      }
    }
  });

  test('every template text explains where it appears', () {
    for (final k in keys) {
      expect((en['@$k'] as Map?)?['description'], isA<String>(), reason: '@$k needs a description for translators');
    }
  });

  test('the generated Dart is up to date with the ARB files', () {
    final generated = File('lib/l10n/nexus_localizations.dart').readAsStringSync();
    for (final k in keys.where((k) => !k.startsWith('@@'))) {
      expect(generated.contains(' $k'), isTrue, reason: '$k missing — run `flutter gen-l10n`');
    }
  });

  test('the native (Android / iOS) texts are up to date with the ARB files', () async {
    final r = await Process.run('dart', ['run', 'tool/gen_native_strings.dart', '--check']);
    expect(r.exitCode, 0, reason: '${r.stderr}\nrun: dart run tool/gen_native_strings.dart');
  });

  test('ku resolves to Sorani and unknown languages to English', () {
    expect(NexusText.resolve(const Locale('ku')), 'ckb');
    expect(NexusText.resolve(const Locale('de')), 'en');
    expect(NexusText.forLocale(const Locale('ar')).chatTitle, 'المحادثة');
  });

  // ── no hard-coded UI text ────────────────────────────────────────────────

  test('no Dart widget hard-codes a text', () {
    // A literal starting with a letter, in a place a person reads it.
    final ui = RegExp(
      r'''(Text\(\s*['"][A-Za-z]|(label|labelText|hintText|tooltip|semanticLabel|semanticsLabel|helperText|errorText|channelName|prompt|title|subtitle|body|message):\s*['"][A-Z][a-z]|\?\?\s*['"][A-Z][a-z][a-z ]+[.!?…]?['"]\s*[,;)])''',
    );
    final offenders = <String>[];
    for (final f in _sources('lib', '.dart')) {
      if (f.path.contains('/l10n/')) continue;
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        final l = lines[i].trimLeft();
        if (l.startsWith('//') || l.startsWith('*') || l.startsWith('///')) continue;
        if (lines[i].contains('l10n-ignore:')) continue;
        if (ui.hasMatch(lines[i])) offenders.add('${f.path}:${i + 1}: ${l.trim()}');
      }
    }
    expect(offenders, isEmpty, reason: 'Put these texts in lib/l10n/nexus_en.arb:\n${offenders.join('\n')}');
  });

  test('no native screen or notification hard-codes a text', () {
    final kotlin = RegExp(r'''(setContentText\("|setContentTitle\("|\btext = "[A-Za-z]|addAction\([^,]+,\s*"|NotificationChannel\([^,]+,\s*"|\.description = "|setTitle\([^)]*"[A-Z]|ifEmpty \{ "[A-Z]|\?: "[A-Z][a-z]+( [a-z]+)*"\))''');
    final swift = RegExp(r'''(\.body = "|\.title = "|localizedCancelTitle = "|localizedReason: "|\?\? "[A-Z][a-z]+( [a-z]+)*"|isEmpty \? "[A-Z])''');
    final offenders = <String>[];
    void scan(Iterable<File> files, RegExp re) {
      for (final f in files) {
        if (f.path.endsWith('NexusStrings.kt') || f.path.endsWith('NexusStrings.swift') || f.path.endsWith('NexusLAStrings.swift')) continue;
        final lines = f.readAsLinesSync();
        for (var i = 0; i < lines.length; i++) {
          final l = lines[i].trimLeft();
          if (l.startsWith('//') || l.startsWith('*') || l.startsWith('/*')) continue;
          if (lines[i].contains('l10n-ignore:')) continue;
          if (re.hasMatch(lines[i])) offenders.add('${f.path}:${i + 1}: ${l.trim()}');
        }
      }
    }

    scan(_sources('android/src/main/kotlin', '.kt'), kotlin);
    scan([..._sources('ios/nexus_flutter/Sources', '.swift'), ..._sources('ios/NexusLiveActivityKit/Sources', '.swift')], swift);
    expect(offenders, isEmpty, reason: 'Add these as `native…` keys in lib/l10n/nexus_en.arb:\n${offenders.join('\n')}');
  });
}
