import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'nexus_localizations_ar.dart';
import 'nexus_localizations_ckb.dart';
import 'nexus_localizations_en.dart';
import 'nexus_localizations_fa.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of NexusLocalizations
/// returned by `NexusLocalizations.of(context)`.
///
/// Applications need to include `NexusLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/nexus_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: NexusLocalizations.localizationsDelegates,
///   supportedLocales: NexusLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the NexusLocalizations.supportedLocales
/// property.
abstract class NexusLocalizations {
  NexusLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static NexusLocalizations of(BuildContext context) {
    return Localizations.of<NexusLocalizations>(context, NexusLocalizations)!;
  }

  static const LocalizationsDelegate<NexusLocalizations> delegate =
      _NexusLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('ar'),
    Locale('ckb'),
    Locale('fa'),
  ];

  /// Chat screen title when the conversation has no name.
  ///
  /// In en, this message translates to:
  /// **'Chat'**
  String get chatTitle;

  /// Under the name while the other person types.
  ///
  /// In en, this message translates to:
  /// **'typing…'**
  String get chatTyping;

  /// Banner while the chat reconnects.
  ///
  /// In en, this message translates to:
  /// **'Connecting…'**
  String get chatConnecting;

  /// Conversation with no messages yet.
  ///
  /// In en, this message translates to:
  /// **'Write a message to start the conversation.'**
  String get chatEmpty;

  /// Placeholder of the message box.
  ///
  /// In en, this message translates to:
  /// **'Write a message…'**
  String get chatHint;

  /// Under a message still being sent.
  ///
  /// In en, this message translates to:
  /// **'Sending…'**
  String get chatSending;

  /// Under your message once the server has it.
  ///
  /// In en, this message translates to:
  /// **'Sent'**
  String get chatSent;

  /// Under your message once it was read.
  ///
  /// In en, this message translates to:
  /// **'Seen'**
  String get chatSeen;

  /// Under a message that could not be sent.
  ///
  /// In en, this message translates to:
  /// **'Not sent — tap to retry'**
  String get chatNotSent;

  /// When the conversation could not be opened.
  ///
  /// In en, this message translates to:
  /// **'Could not open the chat.'**
  String get chatError;

  /// Button to try opening the chat again.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get chatRetry;

  /// Tooltip of the chat screen call button.
  ///
  /// In en, this message translates to:
  /// **'Call'**
  String get chatCall;

  /// Chat: microphone button (screen readers).
  ///
  /// In en, this message translates to:
  /// **'Record a voice message'**
  String get chatRecordVoice;

  /// Chat: while a voice message is being recorded.
  ///
  /// In en, this message translates to:
  /// **'Recording…'**
  String get chatRecording;

  /// Chat: discard the voice message being recorded.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get chatCancelRecording;

  /// Chat: send button (screen readers).
  ///
  /// In en, this message translates to:
  /// **'Send'**
  String get chatSend;

  /// Chat: a voice message (screen readers, previews).
  ///
  /// In en, this message translates to:
  /// **'Voice message'**
  String get chatVoiceMessage;

  /// Chat: play a voice message.
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get chatPlay;

  /// Chat: pause a voice message.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get chatPause;

  /// Chat: microphone permission was refused.
  ///
  /// In en, this message translates to:
  /// **'Allow the microphone to send voice messages.'**
  String get chatMicDenied;

  /// Chat: uploading a voice message failed.
  ///
  /// In en, this message translates to:
  /// **'Could not send the voice message.'**
  String get chatVoiceNotSent;

  /// Chat: a voice message failed to play.
  ///
  /// In en, this message translates to:
  /// **'Could not play this voice message.'**
  String get chatVoiceUnavailable;

  /// Chat: while holding the microphone — sliding sideways discards the recording.
  ///
  /// In en, this message translates to:
  /// **'Slide to cancel'**
  String get chatSlideToCancel;

  /// Chat: shown when the microphone is tapped instead of held.
  ///
  /// In en, this message translates to:
  /// **'Hold to record, release to send'**
  String get chatHoldToRecord;

  /// Chat: button that pauses a locked voice recording.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get chatPauseRecording;

  /// Chat: button that continues a paused voice recording.
  ///
  /// In en, this message translates to:
  /// **'Resume'**
  String get chatResumeRecording;

  /// Chat: discard a locked voice recording (screen readers).
  ///
  /// In en, this message translates to:
  /// **'Delete recording'**
  String get chatDeleteRecording;

  /// Chat: the attach button (screen readers, tooltip).
  ///
  /// In en, this message translates to:
  /// **'Attach a file'**
  String get chatAttach;

  /// Chat: attach menu — pick photos or videos from the gallery.
  ///
  /// In en, this message translates to:
  /// **'Photo or video'**
  String get chatAttachMedia;

  /// Chat: attach menu — pick any document or file.
  ///
  /// In en, this message translates to:
  /// **'File'**
  String get chatAttachFile;

  /// Chat: a picked file is larger than the 10 MB limit.
  ///
  /// In en, this message translates to:
  /// **'Files can be at most 10 MB.'**
  String get chatFileTooLarge;

  /// Chat: more than 10 files were picked; only the first 10 are sent.
  ///
  /// In en, this message translates to:
  /// **'You can send up to 10 files at once.'**
  String get chatTooManyFiles;

  /// Chat: the server refused the file's type (or the virus scanner blocked it).
  ///
  /// In en, this message translates to:
  /// **'This file can\'t be sent. Send an image, video, audio, PDF, text or Office document.'**
  String get chatFileRefused;

  /// Chat: uploading a file failed (network, server).
  ///
  /// In en, this message translates to:
  /// **'Could not send the file.'**
  String get chatFileNotSent;

  /// Chat: a received file or picture failed to load or open.
  ///
  /// In en, this message translates to:
  /// **'Could not open this file.'**
  String get chatFileUnavailable;

  /// Chat: a picture in a message (screen readers, notification previews).
  ///
  /// In en, this message translates to:
  /// **'Photo'**
  String get chatPhoto;

  /// Chat: close the full-screen picture viewer.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get chatClose;

  /// Chat: react to a message (screen readers: the long-press action on a message).
  ///
  /// In en, this message translates to:
  /// **'React'**
  String get chatReact;

  /// Chat: the + button after the quick reactions — opens every emoji.
  ///
  /// In en, this message translates to:
  /// **'More reactions'**
  String get chatMoreReactions;

  /// Chat: title of the list of who reacted to a message; screen-reader label of a message's reactions.
  ///
  /// In en, this message translates to:
  /// **'Reactions'**
  String get chatReactions;

  /// Chat: the tab that lists every reaction to a message (followed by the count).
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get chatReactionsAll;

  /// Chat: you, in the list of who reacted.
  ///
  /// In en, this message translates to:
  /// **'You'**
  String get chatYou;

  /// Chat: under your own reaction in the list — tapping it takes it back.
  ///
  /// In en, this message translates to:
  /// **'Tap to remove'**
  String get chatTapToRemove;

  /// Chat: who reacted, when their name is unknown.
  ///
  /// In en, this message translates to:
  /// **'Someone'**
  String get chatSomeone;

  /// Chat: sending a reaction failed.
  ///
  /// In en, this message translates to:
  /// **'Could not react.'**
  String get chatReactionFailed;

  /// Chat: copy a message's text.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get chatCopy;

  /// Chat: a message's text was copied.
  ///
  /// In en, this message translates to:
  /// **'Copied'**
  String get chatCopied;

  /// Chat: the search box of the emoji picker.
  ///
  /// In en, this message translates to:
  /// **'Search emoji'**
  String get chatSearchEmoji;

  /// Chat: the emoji picker's Recent tab, before any emoji was used.
  ///
  /// In en, this message translates to:
  /// **'No recent emoji'**
  String get chatNoRecentEmoji;

  /// Chat: reply to a message (message menu, screen readers).
  ///
  /// In en, this message translates to:
  /// **'Reply'**
  String get chatReply;

  /// Chat: close the reply preview above the message box (screen readers, tooltip).
  ///
  /// In en, this message translates to:
  /// **'Cancel reply'**
  String get chatCancelReply;

  /// Chat: a quoted message that was deleted.
  ///
  /// In en, this message translates to:
  /// **'This message was deleted'**
  String get chatMessageDeleted;

  /// Chat: a quoted video (when it has no caption).
  ///
  /// In en, this message translates to:
  /// **'Video'**
  String get chatVideo;

  /// Chat: a quoted message that can't be loaded.
  ///
  /// In en, this message translates to:
  /// **'Message not available'**
  String get chatQuoteUnavailable;

  /// Android notification channel for chat messages.
  ///
  /// In en, this message translates to:
  /// **'Messages'**
  String get chatNotificationChannel;

  /// Survey: previous question.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get surveyBack;

  /// Survey: next question.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get surveyNext;

  /// Survey: default text of a link question button.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get surveyContinue;

  /// Survey: default text of the last button.
  ///
  /// In en, this message translates to:
  /// **'Submit'**
  String get surveySubmit;

  /// Survey: yes/no question.
  ///
  /// In en, this message translates to:
  /// **'Yes'**
  String get surveyYes;

  /// Survey: yes/no question.
  ///
  /// In en, this message translates to:
  /// **'No'**
  String get surveyNo;

  /// Survey: placeholder of a text answer.
  ///
  /// In en, this message translates to:
  /// **'Type your answer…'**
  String get surveyAnswerHint;

  /// Survey: placeholder of an email answer (an example address).
  ///
  /// In en, this message translates to:
  /// **'you@example.com'**
  String get surveyEmailHint;

  /// Survey: default thank-you message.
  ///
  /// In en, this message translates to:
  /// **'Thanks for your feedback!'**
  String get surveyThanks;

  /// Call screen title when the caller has no name.
  ///
  /// In en, this message translates to:
  /// **'Call'**
  String get voiceCall;

  /// Call status.
  ///
  /// In en, this message translates to:
  /// **'Connecting…'**
  String get voiceConnecting;

  /// Call status.
  ///
  /// In en, this message translates to:
  /// **'Incoming call'**
  String get voiceIncomingCall;

  /// Call status.
  ///
  /// In en, this message translates to:
  /// **'Ringing…'**
  String get voiceRinging;

  /// Call status.
  ///
  /// In en, this message translates to:
  /// **'On hold'**
  String get voiceOnHold;

  /// Call status.
  ///
  /// In en, this message translates to:
  /// **'Reconnecting…'**
  String get voiceReconnecting;

  /// Call status.
  ///
  /// In en, this message translates to:
  /// **'Busy'**
  String get voiceBusy;

  /// Call status.
  ///
  /// In en, this message translates to:
  /// **'Declined'**
  String get voiceDeclined;

  /// Call status.
  ///
  /// In en, this message translates to:
  /// **'Call cancelled'**
  String get voiceCancelled;

  /// Call status.
  ///
  /// In en, this message translates to:
  /// **'No answer'**
  String get voiceNoAnswer;

  /// Call status.
  ///
  /// In en, this message translates to:
  /// **'Call failed'**
  String get voiceFailed;

  /// Call status.
  ///
  /// In en, this message translates to:
  /// **'Call ended'**
  String get voiceEnded;

  /// Call status before the timer starts.
  ///
  /// In en, this message translates to:
  /// **'Connected'**
  String get voiceConnected;

  /// Call audio quality line, e.g. "Audio good".
  ///
  /// In en, this message translates to:
  /// **'Audio {quality}'**
  String voiceAudioQuality(String quality);

  /// Audio quality word.
  ///
  /// In en, this message translates to:
  /// **'excellent'**
  String get voiceQualityExcellent;

  /// Audio quality word.
  ///
  /// In en, this message translates to:
  /// **'good'**
  String get voiceQualityGood;

  /// Audio quality word.
  ///
  /// In en, this message translates to:
  /// **'fair'**
  String get voiceQualityFair;

  /// Audio quality word.
  ///
  /// In en, this message translates to:
  /// **'poor'**
  String get voiceQualityPoor;

  /// Audio quality word.
  ///
  /// In en, this message translates to:
  /// **'bad'**
  String get voiceQualityBad;

  /// Call button.
  ///
  /// In en, this message translates to:
  /// **'Mute'**
  String get voiceMute;

  /// Call button.
  ///
  /// In en, this message translates to:
  /// **'Speaker'**
  String get voiceSpeaker;

  /// Call button.
  ///
  /// In en, this message translates to:
  /// **'Hold'**
  String get voiceHold;

  /// Phone menu: transferring to a person.
  ///
  /// In en, this message translates to:
  /// **'Connecting you to an agent…'**
  String get ivrConnectingAgent;

  /// Phone menu: after the call.
  ///
  /// In en, this message translates to:
  /// **'Thanks for calling.'**
  String get ivrThanks;

  /// Phone menu button after the call.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get ivrClose;

  /// Phone menu button during the call.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get ivrCancel;

  /// Approval sheet title.
  ///
  /// In en, this message translates to:
  /// **'Sign in to {app}?'**
  String pushAuthSignInTo(String app);

  /// Approval sheet title without an app name.
  ///
  /// In en, this message translates to:
  /// **'Is this you?'**
  String get pushAuthIsThisYou;

  /// Approval sheet: the request timed out.
  ///
  /// In en, this message translates to:
  /// **'expired'**
  String get pushAuthExpired;

  /// Approval sheet.
  ///
  /// In en, this message translates to:
  /// **'This request needs a newer version of the app. Update it, then try again.'**
  String get pushAuthUpdateApp;

  /// Approval sheet: report the request.
  ///
  /// In en, this message translates to:
  /// **'This wasn’t me'**
  String get pushAuthNotMe;

  /// Approval sheet: number matching.
  ///
  /// In en, this message translates to:
  /// **'Enter the number shown on your screen'**
  String get pushAuthEnterNumber;

  /// Approval button.
  ///
  /// In en, this message translates to:
  /// **'Approve'**
  String get pushAuthApprove;

  /// Approval sheet: number matching.
  ///
  /// In en, this message translates to:
  /// **'Tap the number shown on your screen'**
  String get pushAuthTapNumber;

  /// Approval sheet: no number matches.
  ///
  /// In en, this message translates to:
  /// **'None of these — deny'**
  String get pushAuthNoneDeny;

  /// Approval sheet: code display.
  ///
  /// In en, this message translates to:
  /// **'Approve to see a code, then type it on your screen.'**
  String get pushAuthApproveToSeeCode;

  /// Approval button.
  ///
  /// In en, this message translates to:
  /// **'Deny'**
  String get pushAuthDeny;

  /// Approval sheet: code display.
  ///
  /// In en, this message translates to:
  /// **'Type this code on your screen'**
  String get pushAuthTypeCode;

  /// Approval sheet: close after the code.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get pushAuthDone;

  /// Approval error.
  ///
  /// In en, this message translates to:
  /// **'Your fingerprints or face changed since this phone was set up. Set it up again to keep approving.'**
  String get pushAuthKeyInvalidated;

  /// Approval error.
  ///
  /// In en, this message translates to:
  /// **'Too many attempts. Unlock your phone with its PIN, then try again.'**
  String get pushAuthLockout;

  /// Approval error.
  ///
  /// In en, this message translates to:
  /// **'This request was already answered or has expired.'**
  String get pushAuthAlreadyAnswered;

  /// Approval error.
  ///
  /// In en, this message translates to:
  /// **'No connection. Check your internet and try again.'**
  String get pushAuthNoConnection;

  /// Approval error with a technical code.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong ({reason}).'**
  String pushAuthSomethingWrong(String reason);

  /// Biometric prompt when setting up the phone.
  ///
  /// In en, this message translates to:
  /// **'Use this phone to approve sign-ins'**
  String get pushAuthEnrollPrompt;

  /// Default approval notification title.
  ///
  /// In en, this message translates to:
  /// **'Approve sign-in?'**
  String get pushAuthNotificationTitle;

  /// Default approval notification text.
  ///
  /// In en, this message translates to:
  /// **'Tap to review'**
  String get pushAuthNotificationBody;

  /// Android notification channel name.
  ///
  /// In en, this message translates to:
  /// **'Sign-in approvals'**
  String get pushAuthChannel;

  /// In-app message close button (screen readers).
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get inAppClose;

  /// Android notification channel name.
  ///
  /// In en, this message translates to:
  /// **'Live activities'**
  String get liveActivityChannel;

  /// Incoming call screen and notification.
  ///
  /// In en, this message translates to:
  /// **'Incoming call'**
  String get nativeIncomingCall;

  /// Incoming call button.
  ///
  /// In en, this message translates to:
  /// **'Answer'**
  String get nativeAnswer;

  /// Incoming call button.
  ///
  /// In en, this message translates to:
  /// **'Decline'**
  String get nativeDecline;

  /// Missed call notification.
  ///
  /// In en, this message translates to:
  /// **'Missed call'**
  String get nativeMissedCall;

  /// Android notification channel name.
  ///
  /// In en, this message translates to:
  /// **'Missed calls'**
  String get nativeMissedCallsChannel;

  /// Android notification channel description.
  ///
  /// In en, this message translates to:
  /// **'Missed voice calls'**
  String get nativeMissedCallsChannelDescription;

  /// Android notification channel name.
  ///
  /// In en, this message translates to:
  /// **'Incoming calls'**
  String get nativeIncomingCallsChannel;

  /// Android notification channel description.
  ///
  /// In en, this message translates to:
  /// **'Incoming voice calls'**
  String get nativeIncomingCallsChannelDescription;

  /// Notification during a call.
  ///
  /// In en, this message translates to:
  /// **'Ongoing call'**
  String get nativeOngoingCall;

  /// iOS call screen without a caller name.
  ///
  /// In en, this message translates to:
  /// **'Unknown caller'**
  String get nativeUnknownCaller;

  /// iOS Face ID / Touch ID reason.
  ///
  /// In en, this message translates to:
  /// **'Approve'**
  String get nativeApprove;

  /// iOS Face ID / Touch ID cancel button.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get nativeCancel;

  /// iOS Live Activity when it was canceled.
  ///
  /// In en, this message translates to:
  /// **'Canceled'**
  String get nativeCanceled;

  /// Default Android notification channel name.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get pushChannel;

  /// Phone menu: nobody can take the call.
  ///
  /// In en, this message translates to:
  /// **'All agents are busy right now. Please try again later.'**
  String get ivrAgentsBusy;

  /// Phone menu: generic ending.
  ///
  /// In en, this message translates to:
  /// **'Please try again later.'**
  String get ivrTryLater;
}

class _NexusLocalizationsDelegate
    extends LocalizationsDelegate<NexusLocalizations> {
  const _NexusLocalizationsDelegate();

  @override
  Future<NexusLocalizations> load(Locale locale) {
    return SynchronousFuture<NexusLocalizations>(
      lookupNexusLocalizations(locale),
    );
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['ar', 'ckb', 'en', 'fa'].contains(locale.languageCode);

  @override
  bool shouldReload(_NexusLocalizationsDelegate old) => false;
}

NexusLocalizations lookupNexusLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ar':
      return NexusLocalizationsAr();
    case 'ckb':
      return NexusLocalizationsCkb();
    case 'en':
      return NexusLocalizationsEn();
    case 'fa':
      return NexusLocalizationsFa();
  }

  throw FlutterError(
    'NexusLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
