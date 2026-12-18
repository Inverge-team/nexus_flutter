/// Every text the SDK shows comes from `lib/l10n/nexus_<lang>.arb` — never a
/// string literal in a widget. This picks the right language:
///
///   * in a widget: [NexusText.of] — the app's registered
///     `NexusLocalizations.delegate`, else the app's current locale (no setup)
///   * without a BuildContext (notifications, prompts): [NexusText.current] —
///     the last locale the app showed, else the phone's language
///
/// The app's locale is also handed to the native side (call screen, call
/// notifications) so they speak the app's language even when Flutter isn't
/// running. A language without a translation falls back to English.
library;

import 'dart:async';
import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/widgets.dart';

import '../l10n/nexus_localizations.dart';
import '../nexus_platform_interface.dart';

abstract final class NexusText {
  static Locale? _app;

  /// The SDK's texts for the language this widget is shown in.
  static NexusLocalizations of(BuildContext context) {
    final locale = Localizations.maybeLocaleOf(context);
    if (locale != null) syncAppLocale(locale);
    final registered = Localizations.of<NexusLocalizations>(context, NexusLocalizations);
    return registered ?? forLocale(locale ?? _app ?? PlatformDispatcher.instance.locale);
  }

  /// The SDK's texts where there is no widget (notifications, system prompts).
  static NexusLocalizations get current => forLocale(_app ?? PlatformDispatcher.instance.locale);

  /// The texts for [locale]; `ku` is treated as Sorani (`ckb`), anything
  /// without a translation as English.
  static NexusLocalizations forLocale(Locale locale) => lookupNexusLocalizations(Locale(resolve(locale)));

  /// The supported language code used for [locale].
  static String resolve(Locale locale) {
    final code = locale.languageCode == 'ku' ? 'ckb' : locale.languageCode;
    return NexusLocalizations.supportedLocales.any((l) => l.languageCode == code) ? code : 'en';
  }

  /// Remember the app's language and pass it to the native side. Cheap to call
  /// often: only a change reaches the platform.
  static void syncAppLocale(Locale locale) {
    if (_app?.languageCode == locale.languageCode) return;
    _app = locale;
    final code = resolve(locale);
    scheduleMicrotask(() => NexusPlatform.instance.setLocale(code).catchError((Object _) {}));
  }
}
