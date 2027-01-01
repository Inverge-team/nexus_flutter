// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'nexus_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class NexusLocalizationsEn extends NexusLocalizations {
  NexusLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get chatTitle => 'Chat';

  @override
  String get chatTyping => 'typing…';

  @override
  String get chatConnecting => 'Connecting…';

  @override
  String get chatEmpty => 'Write a message to start the conversation.';

  @override
  String get chatHint => 'Write a message…';

  @override
  String get chatSending => 'Sending…';

  @override
  String get chatSent => 'Sent';

  @override
  String get chatSeen => 'Seen';

  @override
  String get chatNotSent => 'Not sent — tap to retry';

  @override
  String get chatError => 'Could not open the chat.';

  @override
  String get chatRetry => 'Retry';

  @override
  String get chatCall => 'Call';

  @override
  String get chatRecordVoice => 'Record a voice message';

  @override
  String get chatRecording => 'Recording…';

  @override
  String get chatCancelRecording => 'Cancel';

  @override
  String get chatSend => 'Send';

  @override
  String get chatVoiceMessage => 'Voice message';

  @override
  String get chatPlay => 'Play';

  @override
  String get chatPause => 'Pause';

  @override
  String get chatMicDenied => 'Allow the microphone to send voice messages.';

  @override
  String get chatVoiceNotSent => 'Could not send the voice message.';

  @override
  String get chatVoiceUnavailable => 'Could not play this voice message.';

  @override
  String get chatSlideToCancel => 'Slide to cancel';

  @override
  String get chatHoldToRecord => 'Hold to record, release to send';

  @override
  String get chatPauseRecording => 'Pause';

  @override
  String get chatResumeRecording => 'Resume';

  @override
  String get chatDeleteRecording => 'Delete recording';

  @override
  String get chatAttach => 'Attach a file';

  @override
  String get chatAttachMedia => 'Photo or video';

  @override
  String get chatAttachFile => 'File';

  @override
  String get chatFileTooLarge => 'Files can be at most 10 MB.';

  @override
  String get chatTooManyFiles => 'You can send up to 10 files at once.';

  @override
  String get chatFileRefused =>
      'This file can\'t be sent. Send an image, video, audio, PDF, text or Office document.';

  @override
  String get chatFileNotSent => 'Could not send the file.';

  @override
  String get chatFileUnavailable => 'Could not open this file.';

  @override
  String get chatPhoto => 'Photo';

  @override
  String get chatClose => 'Close';

  @override
  String get chatReact => 'React';

  @override
  String get chatMoreReactions => 'More reactions';

  @override
  String get chatReactions => 'Reactions';

  @override
  String get chatReactionsAll => 'All';

  @override
  String get chatYou => 'You';

  @override
  String get chatTapToRemove => 'Tap to remove';

  @override
  String get chatSomeone => 'Someone';

  @override
  String get chatReactionFailed => 'Could not react.';

  @override
  String get chatCopy => 'Copy';

  @override
  String get chatCopied => 'Copied';

  @override
  String get chatSearchEmoji => 'Search emoji';

  @override
  String get chatNoRecentEmoji => 'No recent emoji';

  @override
  String get chatReply => 'Reply';

  @override
  String get chatCancelReply => 'Cancel reply';

  @override
  String get chatMessageDeleted => 'This message was deleted';

  @override
  String get chatVideo => 'Video';

  @override
  String get chatQuoteUnavailable => 'Message not available';

  @override
  String get chatNotificationChannel => 'Messages';

  @override
  String get surveyBack => 'Back';

  @override
  String get surveyNext => 'Next';

  @override
  String get surveyContinue => 'Continue';

  @override
  String get surveySubmit => 'Submit';

  @override
  String get surveyYes => 'Yes';

  @override
  String get surveyNo => 'No';

  @override
  String get surveyAnswerHint => 'Type your answer…';

  @override
  String get surveyEmailHint => 'you@example.com';

  @override
  String get surveyThanks => 'Thanks for your feedback!';

  @override
  String get voiceCall => 'Call';

  @override
  String get voiceConnecting => 'Connecting…';

  @override
  String get voiceIncomingCall => 'Incoming call';

  @override
  String get voiceRinging => 'Ringing…';

  @override
  String get voiceOnHold => 'On hold';

  @override
  String get voiceReconnecting => 'Reconnecting…';

  @override
  String get voiceBusy => 'Busy';

  @override
  String get voiceDeclined => 'Declined';

  @override
  String get voiceCancelled => 'Call cancelled';

  @override
  String get voiceNoAnswer => 'No answer';

  @override
  String get voiceFailed => 'Call failed';

  @override
  String get voiceEnded => 'Call ended';

  @override
  String get voiceConnected => 'Connected';

  @override
  String voiceAudioQuality(String quality) {
    return 'Audio $quality';
  }

  @override
  String get voiceQualityExcellent => 'excellent';

  @override
  String get voiceQualityGood => 'good';

  @override
  String get voiceQualityFair => 'fair';

  @override
  String get voiceQualityPoor => 'poor';

  @override
  String get voiceQualityBad => 'bad';

  @override
  String get voiceMute => 'Mute';

  @override
  String get voiceSpeaker => 'Speaker';

  @override
  String get voiceHold => 'Hold';

  @override
  String get ivrConnectingAgent => 'Connecting you to an agent…';

  @override
  String get ivrThanks => 'Thanks for calling.';

  @override
  String get ivrClose => 'Close';

  @override
  String get ivrCancel => 'Cancel';

  @override
  String pushAuthSignInTo(String app) {
    return 'Sign in to $app?';
  }

  @override
  String get pushAuthIsThisYou => 'Is this you?';

  @override
  String get pushAuthExpired => 'expired';

  @override
  String get pushAuthUpdateApp =>
      'This request needs a newer version of the app. Update it, then try again.';

  @override
  String get pushAuthNotMe => 'This wasn’t me';

  @override
  String get pushAuthEnterNumber => 'Enter the number shown on your screen';

  @override
  String get pushAuthApprove => 'Approve';

  @override
  String get pushAuthTapNumber => 'Tap the number shown on your screen';

  @override
  String get pushAuthNoneDeny => 'None of these — deny';

  @override
  String get pushAuthApproveToSeeCode =>
      'Approve to see a code, then type it on your screen.';

  @override
  String get pushAuthDeny => 'Deny';

  @override
  String get pushAuthTypeCode => 'Type this code on your screen';

  @override
  String get pushAuthDone => 'Done';

  @override
  String get pushAuthKeyInvalidated =>
      'Your fingerprints or face changed since this phone was set up. Set it up again to keep approving.';

  @override
  String get pushAuthLockout =>
      'Too many attempts. Unlock your phone with its PIN, then try again.';

  @override
  String get pushAuthAlreadyAnswered =>
      'This request was already answered or has expired.';

  @override
  String get pushAuthNoConnection =>
      'No connection. Check your internet and try again.';

  @override
  String pushAuthSomethingWrong(String reason) {
    return 'Something went wrong ($reason).';
  }

  @override
  String get pushAuthEnrollPrompt => 'Use this phone to approve sign-ins';

  @override
  String get pushAuthNotificationTitle => 'Approve sign-in?';

  @override
  String get pushAuthNotificationBody => 'Tap to review';

  @override
  String get pushAuthChannel => 'Sign-in approvals';

  @override
  String get inAppClose => 'Close';

  @override
  String get liveActivityChannel => 'Live activities';

  @override
  String get nativeIncomingCall => 'Incoming call';

  @override
  String get nativeAnswer => 'Answer';

  @override
  String get nativeDecline => 'Decline';

  @override
  String get nativeMissedCall => 'Missed call';

  @override
  String get nativeMissedCallsChannel => 'Missed calls';

  @override
  String get nativeMissedCallsChannelDescription => 'Missed voice calls';

  @override
  String get nativeIncomingCallsChannel => 'Incoming calls';

  @override
  String get nativeIncomingCallsChannelDescription => 'Incoming voice calls';

  @override
  String get nativeOngoingCall => 'Ongoing call';

  @override
  String get nativeUnknownCaller => 'Unknown caller';

  @override
  String get nativeApprove => 'Approve';

  @override
  String get nativeCancel => 'Cancel';

  @override
  String get nativeCanceled => 'Canceled';

  @override
  String get pushChannel => 'Notifications';

  @override
  String get ivrAgentsBusy =>
      'All agents are busy right now. Please try again later.';

  @override
  String get ivrTryLater => 'Please try again later.';
}
