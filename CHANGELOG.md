## 1.19.0
### Added — Live Chat: clickable links (opt-in)
- `clickableLinks` on `NexusChatView` / `NexusChatScreen` /
  `Nexus.instance.openChat` (default **false** — links stay plain text):
  `https://…`, `www.…`, bare domains and emails become tappable (browser, or
  the mail app); `onOpenLink(uri)` to open them your own way. Only
  http/https/mailto links, never with credentials.
- `chatLinkParts` / `ChatTextPart` for custom UIs (same rule as the website
  widget and the Agents Workspace).

## 1.18.0
### Added — Live Chat: replies
- Swipe a message towards the end of the line (right; left in RTL) to reply —
  the arrow follows the finger, a vibration marks the point — or hold it and
  choose Reply. The message box shows the quoted message (name, text or
  📷/🎤/file, picture thumbnail) with × to cancel; text, voice messages and
  files all go as the reply.
- Replies carry the quote on top; tapping it scrolls to the original (loading
  older messages when needed) and flashes it. An original that isn't loaded is
  fetched once by its position and shown.
- `NexusChat.send/sendFiles/sendVoice(replyTo:)`, `ChatEvent.replyTo` /
  `replyToSeq`, `NexusChat.message`, `loadQuoted`, `loadUntil`. Screen readers
  get a Reply action on every message.

### Added — Live Chat: message reactions
- Hold a message: the chat dims, the message lifts, quick reactions pop up
  above it (👍 ❤️ 😂 😮 😢 🙏) with **+** for every emoji (search, recents,
  skin tones), and Copy below it. One reaction per person — a new one
  replaces yours; tapping your highlighted reaction takes it back.
- Reactions show in a pill on the bubble's edge (up to three emoji + count);
  tap it to see who reacted and remove yours. Live for everyone in the
  conversation; in support chats the team's reaction (one for the team) shows
  too, and the user's reaction reaches the Agents Workspace.
- `NexusChat.react(threadId, eventId, emoji)` (null = remove; optimistic,
  undone if refused), `ChatEvent.reactions` / `reactionOf(userId)`,
  `ChatReaction`. Message text is no longer selectable in the bubble (holding
  opens the menu; use Copy).
- New dependency: `emoji_picker_flutter` (^4.5.4). New texts in every language.

### Added — Live Chat: send photos and files
- The chat screen has an attach button: photos and videos from the gallery, or
  documents (images, video, audio, PDF, text/CSV, Word/Excel/PowerPoint), up to
  10 MB each and 10 per message; text already typed is sent as the caption.
  iPhone photos/videos are picked as JPEG/H.264 so every device can show them.
  No permissions or Info.plist entries needed.
- Received pictures show in the conversation (tap for a full-screen, zoomable
  viewer); other files show name and size and open in the system viewer.
  Expired signed links are renewed automatically.
- `NexusChatView` / `NexusChatScreen` / `Nexus.instance.openChat`: `allowFiles`
  (default true) and `onOpenFile(file, url)` to open files your own way.
- `NexusChat.sendFile`, `sendFiles` (one message, optional caption),
  `uploadFile`, `fileLink`, `downloadFile`, `maxFileBytes`,
  `maxFilesPerMessage`; `ChatAttachment`; `ChatFile.isImage` / `isVideo` and a
  public constructor; `PendingMessage.files` (shown while sending, persisted).
  Too-large files are refused before uploading (`ChatException` code
  `file_too_large`).
- New dependencies: `file_picker`, `url_launcher`. New texts in every language.

## 1.17.1
### Fixed — Live Chat with API keys restricted to apps
- Starting a Live Chat with the API key (`/app-session`) now sends the app's
  identity (Android package + signing certificate, iOS bundle ID) and, when the
  key requires it, the Shield token — like every other Nexus request. Keys with
  an application restriction no longer refuse it as "Request names no app".

## 1.17.0
### Added — Live Chat message notifications
- Messages reach users who aren't looking at the conversation as a
  notification on every phone they are signed in on — one per conversation
  (Android posts it itself in a "Messages" channel; iOS shows the alert),
  removed once the conversation is read here or on another phone.
- The phone is linked to the chat user automatically when a chat starts
  (needs `pushEnabled`); `Nexus.instance.reset()` unlinks it.
- `Nexus.instance.onChatNotificationOpened` + `NexusChatOpen` (thread id, kind,
  external ref): open the conversation. A tap that launched the app waits until
  the handler is set.
- The chat screen reports the conversation on screen
  (`NexusChat.viewing`), so its own messages don't notify.

### Added — Voice messages in Live Chat
- The chat screen plays voice messages in place (play / pause, seek, length) —
  e.g. those your agents send from the Agents Workspace. Expired file links are
  renewed automatically.
- With an empty message box the send button becomes a microphone, working the
  way people know from their messenger: **hold** to record and **release** to
  send; **slide sideways** to cancel (towards the start of the line, so to the
  right in Arabic and Kurdish); **slide up** to lock and record hands-free: the
  live wave and time on top, and below them delete, a **Pause / Resume** button
  and send. A quick tap explains the gesture; the first
  hold only asks for the microphone. Haptic feedback on start, lock and cancel.
  With a screen reader on, a tap starts a locked recording.
- The chat screen's icons are Iconsax (new dependency `iconsax_flutter`).
- Recordings are AAC (`.m4a`, speech quality, about 0.25 MB a minute) and stop
  by themselves (and are sent) after 5 minutes.
- `NexusChat.sendVoice(threadId, bytes)` and `NexusChat.refreshFile(...)` for
  your own chat UI; `ChatFile.isAudio` and `ChatFile.expiresAt`.
- `NexusChatStrings` gains optional voice texts (unset ones use the SDK's
  translations, so strings you build yourself keep working).
- Needs the microphone permission your app already declares for Voice calls
  (`NSMicrophoneUsageDescription` on iOS). Without it, recording stays off
  instead of crashing the app.

### Changed
- New dependencies: `record` (voice recording) and `iconsax_flutter` (icons).
- 16 new texts (voice messages, the recording gesture, the "Messages"
  notification channel), translated into Arabic, Kurdish (Sorani) and Persian.

### Fixed
- `flutter gen-l10n` works again: `generate: true` is back in `pubspec.yaml`
  (1.16.1 removed it, which stopped the translations from being regenerated).
  The publish workflow now keeps the committed translations before its dry run
  instead — a newer Flutter on the runner formats them differently, which is
  what failed the 1.16.0 publish.

## 1.16.1

First release of the 1.16 features below (1.16.0 was tagged but never reached
pub.dev: its publish job regenerated the translation code with a newer Flutter).

### Added — Live Chat
- `Nexus.instance.chat()` (`NexusChat`): support conversations and chats
  between your users, with a persisted outbox, gap-free sync and live updates.
- `Nexus.instance.openChat(...)` opens a ready-made chat screen
  (`NexusChatScreen`), with an optional call button (`onCall`). Build your own
  with `NexusChatView`.

### Added — Every text is translated
- All texts the SDK shows (chat, surveys, call screen, phone menu, sign-in
  approvals, in-app close button, notification channel names, and the native
  Android/iOS call screen and call notifications) now come from ARB files in
  `lib/l10n/`: English, Arabic, Kurdish (Sorani) and Persian. Other languages
  fall back to English. See `lib/l10n/README.md` to add one.
- `NexusLocalizations` (with a `delegate`) and `NexusText` are exported.
- `Nexus.instance.setLocale(locale)` hands your app's language to the native
  call screen and notifications. SDK screens follow your app's locale on their own.

### Changed
- `NexusSurvey.thankYouMessage` is deprecated. Use `customThankYouMessage`
  (the survey's own text, or `null`), then fall back to the translated
  `NexusText.of(context).surveyThanks`.
- `NexusPushAuth.enroll(promptTitle:)` and the notification defaults are now
  translated when you don't pass your own text.

## 1.15.3

### Fixed
- Fix crash when a notification payload contains nested objects, arrays or nulls.

## 1.15.2

### Fixed — Full-width call screen while ringing
- The built-in call screen was only as wide as its content until the call
  connected, so the "Calling…" screen covered a narrow strip of the display
  while the other person was being rung. It now always fills the screen. The
  in-app IVR menu screen had the same problem and is fixed too.

## 1.15.1

### Fixed — Voice call stability
- **One call per tap.** `placeCall` now ignores further calls while one is
  being placed or is live (it returns the current call). A call button tapped
  repeatedly while the first tap waited on the network used to start one call
  per tap, leaving the extras open on the server.
- **A failed call releases its leg.** When a call fails (media connect,
  join or dial error, microphone refused) the SDK now hangs up its own leg on
  the server, so the call ends there too and the other side stops ringing.
- **One hang-up per call.** `hangup()` is idempotent while it is in progress —
  the end button, the native call UI and the media engine firing together send
  a single hang-up.

## 1.15.0

### Added — API-key application restrictions
- **Keys restricted to apps work out of the box.** Every Nexus request and
  socket handshake now carries the app's identity — Android: `X-Android-Package`
  + `X-Android-Cert` (the signing certificate's SHA-256, read natively);
  iOS: `X-Ios-Bundle-Identifier` — so a key restricted to your Android and iOS
  apps (console → API keys → Application restrictions, *Basic*) accepts it with
  no code change. Background isolates (incoming calls, Push Authentication)
  send it too.
- **Shield-attested restrictions.** With `shieldEnabled: true`, when Nexus
  answers `403 api_key_restricted` because a request has no (valid) Shield
  token, the SDK turns Shield signing on, retries once, and keeps signing on
  later launches — HTTP, realtime and DocStore sockets (a fresh proof per
  connect), DocStore HTTP, Push Authentication (Shield's proof in
  `X-Nexus-Shield-Proof`) and the headless voice isolate. `shieldProtectNexus`
  is no longer needed for this.
- Any other restriction refusal is logged once with what to check in the
  console.

## 1.14.1

### Fixed — Live Activities
- **iOS: a repeated start no longer leaves a second Live Activity on the Lock
  Screen.** Every push-to-start creates a new activity, so a second `start` for
  the same id (or a server retry after a lost answer) used to leave two — and
  `end` only reached one, so the other stayed until iOS removed it hours later.
  The SDK now keeps the newest activity for an id and ends older copies at once
  (logged as `duplicates-ended`). The server now also turns a repeated start
  into an update, and sends updates and ends to every copy it knows about.

## 1.14.0

### Fixed — billing suspension
- **One `402 billing_suspended` now stops every call.** The SDK sends nothing for
  the pause the API asks for (`details.retryAfterSeconds`, default 5 minutes):
  telemetry is dropped (not queued for later), requests return `null`, DocStore
  and Push Auth throw `billing_suspended` without a request, and the realtime
  socket stops reconnecting until the pause ends. Then one probe goes out; a
  refusal starts a new pause, success resumes. The pause is saved on the device,
  so restarting the app doesn't skip it. Messaging is never paused.

## 1.13.1

### Fixed — Push
- **Android: tapping a notification while the app was killed now fires
  `push.onOpened`.** The SDK renders every Android notification itself, so the
  tap that cold-starts the app arrives on the launch intent — which FCM's
  `getInitialMessage()` never sees. Native now captures it at activity attach,
  queues it until push starts, and delivers it (open tracking included). A
  relaunch from Recents doesn't replay an old tap.
- `NexusPushOpen` (the type `onOpened` receives) is now exported from
  `package:nexus_flutter/nexus.dart`.

## 1.13.0

**Nexus Push Authentication** — approve sign-ins and actions from a trusted device.

### Added — Push Authentication
- `Nexus.instance.pushAuth.enroll(token)` creates two hardware keys (Android
  Keystore/StrongBox with per-use biometric/credential auth, iOS Secure Enclave
  with `.userPresence`), attests them (key attestation / App Attest) and
  registers the device.
- Requests arrive by push, realtime and on app start/resume; `approve()` /
  `deny(fraud:)` sign over the displayed details. Silent requests are answered
  in the shared FCM background handler.
- `NexusPushAuthSheet` renders every built-in method (number match, tap, code
  display).
- `NexusConfig.pushAuthEnabled` / `pushAuthSilentApproval`.

## 1.12.0

**Nexus DocStore** — the document database, with an offline-first mode.

### Added — DocStore
- `Nexus.instance.docStore(getToken: ({required forceRefresh}) => user.getIdToken(forceRefresh))`
  (or `NexusDocStore(DocStoreOptions(...))`). The token comes from your identity
  provider; security rules see it as `auth`.
- Firestore-style API: `collection('posts').doc(id).get/set/update/delete`,
  `add()`, `where('total', isGreaterThanOrEqualTo: 100)`, `whereFilter(Filter.or([...]))`,
  `Filter.related(...)`, `orderBy`, `limit`, `startAfter(cursor)`, `select`,
  `expand`, `search`, `asOf(DateTime)`, `withCount()`, `all()` stream,
  `count()`, `aggregate({...}, groupBy:)`, `withConverter` for typed models.
- `FieldValue.increment / multiply / minimum / maximum / arrayUnion / arrayRemove /
  arrayPush(keepLast:) / serverTimestamp / delete / merge` — atomic on the server.
- `batch()` and `runTransaction()` (optimistic, retried on a race), `ifVersion`
  preconditions, `history()` and `restore(version)`.
- Live streams: `query.snapshots()` (with `docChanges`), `doc.snapshots()`,
  `query.aggregateSnapshots()` — one shared socket, token refreshed in place,
  stops on `billing_suspended` instead of reconnect-looping.
- **Offline:** `docStore.offline(collections: [...])` — local reads/writes that
  work without a network and sync in the background with per-field hybrid
  logical clocks (concurrent offline edits to different fields both survive).
  Storage: `SharedPreferencesDocStoreStorage` (default), `FileDocStoreStorage(dir)`
  for large replicas (native), `MemoryDocStoreStorage`. `onConflict` reports
  rejected / parked / refused writes.
- `NexusConfig.docStoreEnabled` (default `true`): `false` makes every call throw
  `DocStoreException('service_disabled')` without a request.

## 1.11.0

**Nexus Shield** — app & device integrity: your backend (and Nexus) can tell
requests from your genuine app on a real device apart from scripts,
emulators, modified builds and stolen tokens. Opt-in (`shieldEnabled`);
nothing changes for apps that don't turn it on.

### Added — Shield
- **One-line protection:** `NexusConfig(shieldEnabled: true, shieldHosts:
  ['api.example.com'])`. Every request to those hosts — Dio, `package:http`,
  `HttpClient` — is signed automatically with `X-Nexus-Shield` (a
  device-bound token) and `DPoP` (a single-use proof for that exact method +
  URL). No interceptor to wire. Wildcards (`*.example.com`) work; any
  `HttpOverrides` the app installed earlier is chained, not replaced.
  Third-party hosts never receive the token.
- **Android:** the device key is generated inside StrongBox (or the TEE) and
  certified by Google's hardware key attestation — verified offline by Nexus,
  so it works without Play services. Play Integrity (standard requests) is
  added automatically when the app has a Google Cloud project number in the
  console, and the two are cross-checked server-side to catch spoofed verdicts.
- **iOS:** the device key lives in the Secure Enclave; Apple App Attest
  certifies it once, then every exchange is a counter-checked assertion.
  Needs the `com.apple.developer.devicecheck.appattest-environment`
  entitlement.
- **Device-bound tokens (RFC 9449 DPoP):** a token copied off the device is
  useless — every request needs a fresh proof signed by the non-exportable
  hardware key. Tokens refresh before they expire; failures back off and
  never throw into app code (requests go out unsigned and your backend's
  policy decides).
- Manual APIs when you need them: `Nexus.instance.shield.headers(method:,
  url:, body:)` (pass `body` to bind the proof to the payload),
  `NexusShieldClient` (a `package:http` client) and
  `NexusShieldDioInterceptor` (`package:nexus_flutter/nexus_dio.dart`; for
  web or clients that bypass `dart:io`). `shield.token()`, `shield.current`
  (score + trust level), `onToken`, `onRefused`, `reset()`.
- `shieldDebugToken` — a console-issued token for emulators/simulators and
  CI, where hardware attestation is unavailable. Pass it only in debug builds.
- `shieldProtectNexus` — also sign the SDK's own Nexus calls, for Nexus routes
  protected by a `nexus:` policy.
- `shieldApp` — override which console app this build is (defaults to
  `android:<package>` / `ios:<bundle id>`; a debug `applicationIdSuffix` is
  its own app).

### Native
- Android: `com.google.android.play:integrity:1.6.0` (Play Integrity
  standard API). Hardware attestation uses the platform Keystore — no extra
  dependency.
- iOS: `DeviceCheck` + `CryptoKit` (system frameworks).
- `deviceInfo` now reports the package / bundle id (`appId`).

### Dependencies
- Adds `crypto`.

## 1.10.0

Live Activities, designed in the console. Backward compatible: the plain
contentState API and custom `ActivityAttributes` widgets work as before.

### Added — Live Activity templates
- **`NexusLiveActivityKit`** — a Flutter-free pod with the whole iOS renderer.
  The one-time Widget Extension is three lines (`NexusLiveActivityWidget()`);
  every design then comes from the Nexus console / API with no app update.
  Layouts: steps (with a tracker image riding the steps), progress bar, text;
  theme colours, SF Symbol / bundled / cached-URL images, `{{placeholders}}`,
  live ETA countdown, RTL, Lock Screen + Dynamic Island.
- **Android 16 Live Updates** from the same template — `ProgressStyle` with a
  segment + point per step, the tracker icon, a status chip and an ETA
  chronometer (older Android: ongoing notification + progress bar). Declares
  `POST_PROMOTED_NOTIFICATIONS`.
- `NexusLiveActivityAttributes` is one source file shared by the app and the
  widget pods; decoding is lenient (a bad field degrades that field, never the
  whole activity — iOS would silently drop it).
- The SDK observes ActivityKit automatically: push-to-start tokens, the update
  tokens of push-started activities (incl. after an app restart), and logs a
  diagnostic — warning when the user turned Live Activities off.
- Template images are pre-cached into the optional App Group (`NexusAppGroup`)
  at launch so push-started activities can show them.
- Local API: `liveActivity.start(..., template:)`, `cacheImages(urls)`.

## 1.9.0

In-app messages, rebuilt around the console's new designer. Backward compatible:
messages made before the designer render exactly as before, and apps on older
SDKs keep receiving a plain fallback of designed messages.

### Added — designed in-app messages
Messages built in the console's new in-app designer render natively.

- `NexusInAppMessage.design` (`NexusInAppDesign`) — the block document from
  `content.design`: image, badge, heading, text, buttons (row or stacked),
  spacer, divider; solid / gradient / image frame backgrounds, radius, padding,
  gap, max width, shadow, border; backdrop colour + tap-to-dismiss; close button
  style / side / colour; `fade` / `slide` / `zoom` entrance; auto-dismiss;
  `auto` / `ltr` / `rtl` direction (`auto` follows the copy's script).
- `NexusInAppDesignedView` draws it; `NexusInAppOverlay` uses it automatically
  for designed messages (unless you pass a `messageBuilder`). Same layout rules
  as the console preview.
- New layout `bottom_sheet`.
- Carousel block (`NexusInAppCarouselBlock` / `NexusInAppCarouselCard`): up to 10
  swipeable cards that snap to card boundaries, with peek, page dots and autoplay
  (restarts after a swipe). Card buttons and card taps are reported with their own ids.
- New button action `copy` — puts `value` on the clipboard.
  `NexusInAppButton.value` / `NexusInAppAction.value` carry it.
- Tappable images report a click with the image block's id.

Messages without a design (made before the designer) render exactly as before.

### Added — targeting, personalisation, A/B tests, test sends
- `inApp.setProperties()` / `clearProperties()` — extra properties for audience
  conditions and `{{variables}}`, on top of the identify traits.
- Fetches now send the user's traits, name / email / phone, and device context
  (platform, OS version, app version, language). `identify()` keeps name /
  email / phone in memory and restores them on the next launch; `reset()` clears them.
- `NexusInAppMessage.variantId` / `NexusInAppAction.variantId`; impressions,
  clicks and dismissals report the variant and the install's device key.
- Console test sends (`NexusInAppMessage.isTest`) show immediately, skip triggers
  and caps, and are never reported. Registered test devices listen on a realtime
  room (`inapp-test:<deviceKey>`) for instant delivery; other installs never join it.

## 1.8.0

### Added — Nexus Links, fully automatic
Install the SDK and call `Nexus.init` — no link code needed (`linksEnabled`,
default `true`).

- **Installs** are reported once per install on first launch. Reinstalls are
  detected from the OS install timestamp (even when Android Auto Backup restored
  the app's preferences); apps that merely upgraded the SDK are not counted.
- **Exact Android install attribution** via the Google Play Install Referrer:
  the click-id rides in the store URL's `referrer`, so the install matches the
  link click deterministically (adds `com.android.installreferrer:installreferrer`).
- **Opens** from a Nexus link are reported automatically, once per click.
- **Routing**: when the app's router could not have seen the link — after an
  install (deferred deep link) or when the app was opened by the short link
  itself — the SDK routes to the link's `deep_link_value` by delivering it as a
  platform deep link, so go_router, auto_route or a plain Navigator handle it
  unchanged. Short links (`/l/<slug>`, `/a/<appId>/<slug>`) are consumed
  natively before Flutter routes them, so the app never sees a path it has no
  route for.
- **App Links (Android)** work with zero config: the SDK declares a verified
  filter for `https://services.inverge.net/a/<applicationId>/…`. Register the app
  in the console (Links → Apps).
- **Universal Links (iOS)**: add `applinks:services.inverge.net` to the app's
  Associated Domains once. Both the app-delegate and UIScene lifecycles are
  supported.
- New config: `linkDomains`, `autoRouteDeepLinks`, `onDeepLink` (return `true`
  to take over routing). New API: `links.onLink` (stream), `links.consumePending()`,
  `NexusDeepLink`; `links.attribute()` accepts `slug`.

Uninstall tracking is server-side (silent push probes, opt-in per app in the
console) and needs `pushEnabled`.

## 1.7.1

### Fixed — realtime
- **Realtime now recovers after a dropped connection** (screen lock/unlock, network
  loss, server restart). The socket reconnected, but rooms were re-joined with the
  wrong field (`room` instead of `name`), so the server rejected every re-join with
  `name_required` and no events arrived until the app was restarted.
- **`realtime.emit()` now reaches the server.** It sent `{room, events}`; the gateway
  expects `{name, event}` (as the JS SDK sends), so every emit was rejected.
- **Reconnect on foreground when the app backgrounds mid-reconnect.** The lifecycle
  hook only reconnected if the socket was connected at the moment of backgrounding;
  it now reconnects whenever realtime was in use (new `realtime.isActive`).
- **`realtime.off()` is permanent.** The handler is no longer re-registered on the
  next (re)connect, and calling `on()` twice for one event no longer stacks two
  listeners on the live socket.

## 1.7.0

- **Caller avatar on incoming calls.** Pass `voice.placeCall(callerAvatarUrl: '…')`
  and the callee sees the caller's photo instead of just their initial.
  - **Android**: shown on the lock-screen call notification AND the full-screen ring
    screen — **even when the app is killed / the screen is locked**. The ring is
    posted instantly with the initial and the photo swaps in the moment it downloads,
    so the ring is never delayed by the network. Missed-call notifications carry it
    too. Always falls back to the initial if the URL is missing or unreachable.
  - **In-app call screen** (both platforms): rendered from `NexusCall.remoteAvatar`.
  - **iOS**: the system CallKit ring shows the name only (CallKit exposes no per-call
    image API); the avatar appears on the in-app call screen.
  - Rides in call metadata as `callerAvatar`, threaded through the incoming push and
    the realtime `call.incoming` event. **Use an `https` URL** — the native Android
    loader (unlike Flutter's image loader) blocks cleartext `http` on API 28+. Native
    avatar loads log to `files/nexus_call.log` for on-device diagnosis.

## 1.6.0

**Voice calling now works end-to-end on iOS, at full parity with Android.** iOS gets
its own native calling stack — `NexusVoiceManager.swift` (CallKit `CXProvider` +
PushKit VoIP registry + missed-call notifications), the twin of Android's
self-managed Telecom stack. **One Dart codebase drives both platforms** over the same
method-channel contract; Android behavior is unchanged.

### Added — native iOS calling
- **Killed-app ring over PushKit.** An APNs VoIP push is reported to CallKit
  natively, before the Flutter engine is even up — so the ring is never gated on
  Dart startup. PushKit is registered at launch (requires the `voip` background
  mode; the SDK skips it and logs why if the mode is absent).
- **Full in-call control from the system UI** — answer / decline / hangup / mute /
  hold / DTMF flow into the same handlers Android uses. A cold-launch answer (user
  accepts before the engine is ready) is **buffered natively and replayed** the
  moment the voice service attaches.
- **Caller cancels → missed call.** The ring ends as unanswered (in system Recents)
  and leaves a "Missed call" notification, like Android. The backend now sends the
  cancel to iOS as its own VoIP push (report-then-end, as PushKit requires) rather
  than skipping iOS — so a killed device stops ringing instead of ringing on.
- `Nexus.instance.voice.openMicrophoneSettings()` — deep-links to the app's Settings
  page for the one case iOS never re-prompts (a real permanent denial).

### Changed
- **CallKit owns the audio session.** LiveKit runs in `externalCallSystem` mode and
  its audio engine is gated on CallKit's activate/deactivate window — the fix for the
  classic "connected but silent" CallKit bug. Outgoing calls **must** be reported to
  CallKit on iOS (or the session is never activated); Android still deliberately skips
  native outgoing calls.
- **`flutter_callkit_incoming` removed.** Neither platform depends on a third-party
  calling package any more — both are fully native. `useCallKit(...)` remains as an
  advanced override seam.
- **Microphone is requested through iOS's own `AVCaptureDevice` API**, not a
  permission package. On iOS those packages report "never asked" as *denied*, report a
  failed request as a *permanent* denial, and can be **compiled out by a Podfile flag**
  — in which case they answer "denied" without the OS ever being asked, so no dialog
  ever appears and the permission never even shows up in Settings. A calling SDK
  cannot carry that ambiguity. Android is unchanged and still uses `permission_handler`.
  - The mic is now prewarmed on `voice.init()` and again on **every foreground
    resume**, so it is granted in a foreground session before the first call — a call
    answered from a background VoIP launch can show no dialog at all.
  - Input and output are gated **separately**: with no mic the call still connects and
    plays the other party (receive-only), and the mic is opened **mid-call** the
    instant access is granted — no need to redial.

### Fixed
- **iOS calls connected but the caller heard nothing.** With the mic never granted in
  a foreground session, the call joined receive-only and published no audio track;
  the mic also never appeared under Settings because iOS had never actually been
  asked. Both are resolved by the native `AVCaptureDevice` request + foreground
  prewarm above. (If you still see it: launch the app from its icon once and accept
  the prompt — the grant cannot happen while answering a call.)
- **The CallKit audio gate was applied before any media session existed** ("audio
  device module is unavailable") and so never took effect. It now applies once the
  room is up, with a **watchdog** that opens the audio engine anyway if CallKit's
  `didActivate` never fires — a call can no longer be stranded silent.
- **A call can no longer crash the app over the microphone.** Opening the mic with no
  `NSMicrophoneUsageDescription` in the host Info.plist terminates the process via TCC;
  the SDK now detects the missing key natively and reports it instead of letting an
  unexplained abort happen mid-call. It also warns on a missing `audio` background
  mode (which silently suspends call audio on screen-lock).

### One-time iOS host-app setup (see README)
`voip` + `audio` (+ `remote-notification`) background modes,
`NSMicrophoneUsageDescription`, and an APNs VoIP key in the Nexus console. Everything
else — CallKit, PushKit, WebRTC media, mic handling — is bundled and turnkey with
`voiceEnabled: true`.

## 1.5.0

- **Nexus Voice (CPaaS calling) — turnkey.** Set `voiceEnabled: true` and call;
  the SDK bundles everything (WebRTC media, native CallKit/ConnectionService UI,
  VoIP/FCM incoming-call push registration). No adapters to write.
  - `nexus.voice`: `placeCall(to:, type:)` (app-to-app, PSTN or SIP), plus
    `setMuted`/`setSpeakerphone`/`setHold`/`sendDtmf`/`hangup`; `answer`/`decline`.
  - **Built-in call screen** — a default full-screen call UI auto-shows on any
    active call (outbound + incoming) with mute/speaker/hold/hangup and
    accept/decline. Nothing to build; opt out with `autoShowOverlay: false`.
  - Live call state via `nexus.voice.current` (`ValueListenable<NexusCall?>`) —
    mirrors the server state machine (ringing/connected/onHold/…) with live MOS.
  - **Incoming calls ring the native screen even when the app is closed** — the
    SDK registers the device's VoIP/FCM token and the Nexus backend pushes the
    ring; Accept/Decline/mute/hold from the system UI are wired automatically.
  - Bundles `livekit_client` + `flutter_callkit_incoming` internally. One-time
    OS setup only (iOS VoIP background mode + APNs key in console); see README.
  - Never-crash rule: all media/native/push failures surface as a failed/ended
    call state, never a thrown exception.

## 1.4.1

- Hardening: the SDK can never crash the host app.
  - The telemetry outbox is now memory-capped (512 KB total) and drops the
    oldest items under sustained pressure, so a burst of telemetry can no longer
    grow the queue into an out-of-memory / main-thread-stall hazard.
  - Bulky, best-effort payloads (session-replay batches) are held in memory and
    delivered best-effort, but never persisted — keeping the durable store tiny
    so it can't bloat local storage or its re-serialization stall the app.
  - The global error handlers now swallow any failure inside our own reporting,
    so error capture can never disrupt the app's error handling.

## 1.4.0

- Live Activities. One cross-platform API for a live, updating view of an
  in-progress event. Enable with `liveActivityEnabled: true`.
  - **iOS** — ActivityKit on the Lock Screen / Dynamic Island. A turn-key default
    attributes type (`NexusLiveActivityAttributes`) + a copy-paste Widget
    Extension template (`ios/NexusLiveActivityWidget/`); the SDK manages the
    lifecycle and registers push-to-start (17.2+) + update tokens. Or manage your
    own typed `ActivityAttributes` and register tokens via `nexus.liveActivity`.
  - **Android** — a live ongoing notification (progress / status) the SDK renders
    natively from the server's data message or via `nexus.liveActivity`.
  - Drive it server-side from the dashboard / Live Activity API (start / update /
    end), or locally with `nexus.liveActivity.start/update/end`.

## 1.3.0

- In-app messages (OneSignal-style). Set `inAppEnabled: true`; the SDK fetches
  active messages, evaluates triggers (session start / custom event) + frequency
  caps locally, and shows modals / banners / center / fullscreen with buttons.
  Impressions and clicks are reported automatically; `nexus.inApp.onAction`
  surfaces button taps (dismiss / open URL / track event). Compose them in the
  console (In-app messages).
- Overlays auto-mount. Surveys and in-app messages no longer require a
  `MaterialApp.builder` — the SDK inserts the overlay into the app's root overlay
  itself (`autoShowOverlay`, default `true`; set `false` to mount
  `NexusSurveyOverlay` / `NexusInAppOverlay` yourself).

## 1.2.0

- Push: rich notifications. Campaigns composed with action buttons, Android large/
  big/small icon + lockscreen visibility + accent colour, iOS badge/relevance/
  interruption level/subtitle, and web icon/image/badge are honoured on delivery.
  - **Android** renders every notification natively (no third-party packages) in
    **all app states** — foreground, background and killed — so action buttons
    and rich media are consistent everywhere. Campaigns are delivered as
    high-priority data messages and a background handler draws them.
  - **iOS** ships a ready-to-use Notification Service Extension
    (`ios/NexusNotificationServiceExtension/`) that turns the payload into action
    buttons + attached images in every state (one-time app setup, see README).
  - New `push.onOpened` callback surfaces the open — including which action button
    was tapped and its URL.

## 1.1.0

Push notifications, matured — foreground display, localization, and subscriber tags.

- **Foreground notifications.** FCM never draws a notification while the app is
  open — the SDK now renders it using its **own native code** (no third-party
  packages): iOS presents the banner via the Firebase SDK
  (`setForegroundNotificationPresentationOptions`), Android posts the notification
  from the Nexus plugin and forwards taps back for open attribution. Configurable
  with `pushForegroundDisplay` (default `true`), `pushAndroidChannelId` and
  `pushAndroidChannelName`.
- **Localized notifications.** `push.setLanguage('en')` attaches the user's app
  language to the device token; campaigns composed with per-language translations
  (console → Push → Localize) are delivered in each device's language, falling back
  to the campaign default then the base message (`en-US` → `en`). Works before or
  after push is enabled.
- **Subscriber tags.** `push.setTag('role', 'client')` / `setTags({...})` /
  `removeTag(key)` / `clearTags()` attach OneSignal-style key/value tags to the
  device token. Build tag-condition segments in the console (Tag is / is not /
  contains / exists / does not exist) to target campaigns and automations. Tags
  sync immediately when a token exists, otherwise on the next registration.

## 1.0.4

- Add Nexus Push (`context.nexus.push` / `Nexus.instance.push`).
  - **Turn-key**: set `pushEnabled: true` and the SDK handles everything —
    permission, FCM token acquisition + registration (correlated to the journey
    identity), token refresh, and open tracking. No push code in your app; only
    the standard Firebase config is required. Bundles `firebase_core` +
    `firebase_messaging`.
  - **Advanced/BYO**: `registerToken` / `reportOpen` / `unregister` for apps that
    manage their own tokens (e.g. raw APNs). `reportOpen` reads `nexus_campaign_id`
    for delivery + A/B outcomes.

## 1.0.3

- `identify()` now accepts an optional `phone` number (alongside `email`/`name`/
  `traits`) — sent to the backend and persisted with the identity.
- Persist the identified end-user across app launches. Once `identify()` names
  the user, the identity is remembered on device and restored on the next cold
  start, so every session is attributed to that user instead of starting a new
  anonymous one. Never identified → still anonymous, as before. `reset()` clears
  the persisted identity (and is now async).
- `context.nexus` is now safe to call from any widget lifecycle method,
  including `initState()` and `dispose()`. `NexusScope.of` no longer registers
  an inherited-widget dependency and only consults the scope while the element
  is mounted (the Nexus instance is a stable singleton), fixing both the
  "dependOnInheritedWidgetOfExactType called before initState completed" and the
  "Looking up a deactivated widget's ancestor is unsafe" assertions.

## 1.0.2

- Backend base url updated.

## 1.0.1

- Drop package_info_plus (pulls dart:io/win32); source app metadata from the
  native device-info channel instead → WASM-compatible, clean platform graph.
- Rename the iOS/macOS Swift package dirs from `nexus` to `nexus_flutter` (the
  plugin name) so Flutter/pana detect Swift Package Manager support.
- Result: 30 conventions + 20 docs + 20 platform + 50 analysis + 40 deps = 160.


## 1.0.0

* Identity
* Sessions
* Events (analytics)
* Logs
* Errors & crashes
* Feature flags
* Remote Config
* Deep links & attribution
* Realtime
* Session replay
* Surveys
* Lifecycle, flushing & disposal