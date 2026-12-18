# Nexus Flutter SDK — translations

Every text the SDK shows lives here — the chat screen, surveys, the call
screen, the phone menu, sign-in approvals, in-app messages, notification
channel names, AND the native Android / iOS call screen and call
notifications. Nothing a person reads is hard-coded in the SDK's code; a test
(`test/l10n_test.dart`) fails if one is.

| File | Language |
|---|---|
| `nexus_en.arb` | English — the template (every key, with a description) |
| `nexus_ar.arb` | Arabic |
| `nexus_ckb.arb` | Kurdish (Sorani) — also used for `ku` |
| `nexus_fa.arb` | Persian |

A language without a translation falls back to English.

## Add a language

1. Copy `nexus_en.arb` to `nexus_<code>.arb` (e.g. `nexus_tr.arb`), set
   `"@@locale": "<code>"` and translate every value. Leave out the `@key`
   blocks — they only describe the text for translators.
2. Keep `{placeholders}` exactly as they are (`{app}`, `{quality}`, `{reason}`).
3. Regenerate and test:

   ```sh
   flutter gen-l10n
   dart run tool/gen_native_strings.dart
   flutter test test/l10n_test.dart
   ```

   `lib/l10n/untranslated.json` must stay `{}`.

## Add a text (SDK developers)

1. Add the key to `nexus_en.arb` with a `description` saying where it
   appears, and to every other `nexus_<lang>.arb`. Prefix it with its area:
   `chat…`, `survey…`, `voice…`, `ivr…`, `pushAuth…`, `inApp…`,
   `liveActivity…`, `push…`. Texts the **native** side shows start with
   `native…`.
2. Run the two commands above.
3. Use it:
   - in a widget: `NexusText.of(context).yourKey`
   - without a `BuildContext` (notification defaults, system prompts):
     `NexusText.current.yourKey`
   - Kotlin: `NexusStrings.yourKey(context)` (key without the `native` prefix)
   - Swift: `NexusStrings.yourKey` (`NexusLAStrings` in the Live Activity widget)

The generated files (`nexus_localizations*.dart`, `NexusStrings.kt`,
`NexusStrings.swift`, `NexusLAStrings.swift`) are committed — never edit them
by hand.

A literal nobody reads (a crash-report field, a product name) may stay in
code, marked on its line with `// l10n-ignore: <why>`.

## Which language is shown

- **Widgets** follow the app: its registered `NexusLocalizations.delegate`,
  else the locale of the `MaterialApp` — no setup needed.
- **Native texts** (call screen, call notifications, Face ID prompt) follow
  the last language the app showed an SDK screen in, else the phone's. If
  your app has its own language picker, also call
  `Nexus.instance.setLocale(locale)` when it changes.
