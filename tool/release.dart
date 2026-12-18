// Prepare a release on dev — the one place a version is bumped:
//
//   dart run tool/release.dart minor        # 1.16.1 → 1.17.0  (new features)
//   dart run tool/release.dart patch        # 1.16.1 → 1.16.2  (fixes)
//   dart run tool/release.dart major        # 1.16.1 → 2.0.0   (breaking changes)
//   dart run tool/release.dart 1.17.0       # an exact version
//
// It sets `version:` in pubspec.yaml, `nexusFlutterVersion` (the SDK version
// reported to the backend), and renames CHANGELOG.md's `## Unreleased` section
// to the new version. Then commit, push dev and merge dev → main:
// tag-release.yml tags v<version> and publish.yml publishes it.
//
// Write the release notes under `## Unreleased` as you go; this refuses to run
// without them, so a release never goes out undocumented.
import 'dart:io';

const _pubspec = 'pubspec.yaml';
const _changelog = 'CHANGELOG.md';
const _versionConst = 'lib/src/push_auth/push_auth_service.dart';

void main(List<String> args) {
  if (args.length != 1) _die('Usage: dart run tool/release.dart patch|minor|major|<x.y.z>');
  final pubspec = File(_pubspec).readAsStringSync();
  final m = RegExp(r'^version:\s*(\d+)\.(\d+)\.(\d+)\s*$', multiLine: true).firstMatch(pubspec);
  if (m == null) _die('No x.y.z `version:` in $_pubspec.');
  final current = [for (var i = 1; i <= 3; i++) int.parse(m.group(i)!)];
  final next = switch (args.single) {
    'major' => '${current[0] + 1}.0.0',
    'minor' => '${current[0]}.${current[1] + 1}.0',
    'patch' => '${current[0]}.${current[1]}.${current[2] + 1}',
    final v when RegExp(r'^\d+\.\d+\.\d+$').hasMatch(v) => v,
    _ => _die('Unknown bump "${args.single}" — use patch, minor, major or x.y.z.'),
  };
  final was = current.join('.');
  if (next == was) _die('$_pubspec is already $next.');

  final changelog = File(_changelog).readAsStringSync();
  if (!RegExp(r'^## Unreleased\s*$', multiLine: true).hasMatch(changelog)) {
    _die('$_changelog has no "## Unreleased" section. Write the release notes under one at the top first.');
  }
  if (RegExp('^## ${RegExp.escape(next)}\\s*\$', multiLine: true).hasMatch(changelog)) {
    _die('$_changelog already has a "## $next" section.');
  }

  final constFile = File(_versionConst).readAsStringSync();
  final constRe = RegExp(r"const nexusFlutterVersion = '[^']*';");
  if (!constRe.hasMatch(constFile)) _die('nexusFlutterVersion not found in $_versionConst.');

  File(_pubspec).writeAsStringSync(pubspec.replaceFirst(m.group(0)!, 'version: $next'));
  File(_changelog).writeAsStringSync(changelog.replaceFirst(RegExp(r'^## Unreleased\s*$', multiLine: true), '## $next'));
  File(_versionConst).writeAsStringSync(constFile.replaceFirst(constRe, "const nexusFlutterVersion = '$next';"));

  stdout.writeln('$was → $next ($_pubspec, $_changelog, nexusFlutterVersion).');
  stdout.writeln('Next: commit, push dev, merge dev → main — tag-release.yml tags v$next and publish.yml publishes it.');
}

Never _die(String message) {
  stderr.writeln(message);
  exit(1);
}
