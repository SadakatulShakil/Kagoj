import 'package:get/get.dart';

/// All UI strings, Bangla-first. Every key MUST exist in both maps —
/// `test/core/translations_parity_test.dart` enforces it.
class AppTranslations extends Translations {
  static const String bn = 'bn';
  static const String en = 'en';
  static const List<String> supportedLanguages = [bn, en];

  @override
  Map<String, Map<String, String>> get keys => {bn: bnStrings, en: enStrings};

  static const Map<String, String> bnStrings = {
    // App
    'app.name': 'কাগজ',
    'app.tagline': 'আপনার সব কাগজ, এক জায়গায়',

    // Common
    'common.ok': 'ঠিক আছে',
    'common.cancel': 'বাতিল',
    'common.retry': 'আবার চেষ্টা করুন',
    'common.save': 'সংরক্ষণ',
    'common.delete': 'মুছুন',
    'common.edit': 'সম্পাদনা',
    'common.close': 'বন্ধ করুন',
    'common.continue': 'এগিয়ে যান',
    'common.loading': 'লোড হচ্ছে…',
    'common.language': 'ভাষা',
    'common.theme': 'থিম',
    'common.bangla': 'বাংলা',
    'common.english': 'English',

    // Theme
    'theme.system': 'সিস্টেম অনুযায়ী',
    'theme.light': 'লাইট',
    'theme.dark': 'ডার্ক',

    // States
    'state.empty_title': 'এখানে কিছু নেই',
    'state.empty_message': 'নতুন কিছু যোগ করলে এখানে দেখা যাবে।',
    'state.error_title': 'কিছু একটা সমস্যা হয়েছে',
    'state.offline_title': 'ইন্টারনেট সংযোগ নেই',
    'state.offline_message':
        'আপনার কাগজ ফোনেই নিরাপদে আছে। সংযোগ ফিরলে বাকি কাজ নিজে থেকেই হবে।',
    'state.offline_banner': 'অফলাইন — সংযোগ ফিরলে সিঙ্ক হবে',
    'state.back_online': 'আবার অনলাইন',

    // Errors
    'error.offline': 'ইন্টারনেট সংযোগ নেই।',
    'error.network':
        'সার্ভারের সাথে যোগাযোগ করা যাচ্ছে না। একটু পরে চেষ্টা করুন।',
    'error.quota_user':
        'এই মাসের ফ্রি AI রিডিং শেষ। কাগজটি সংরক্ষিত আছে, পরের মাসে বা আপগ্রেড করলে পড়া হবে।',
    'error.quota_service':
        'AI এখন ব্যস্ত। কাগজটি সংরক্ষিত আছে, একটু পরে নিজে থেকেই পড়া হবে।',
    'error.ai_safety':
        'এই কাগজটি AI দিয়ে পড়া গেল না। আপনি নিজে তথ্য লিখে রাখতে পারেন।',
    'error.ai_invalid':
        'AI ঠিকমতো পড়তে পারেনি। আবার চেষ্টা করা হবে, অথবা নিজে তথ্য লিখুন।',
    'error.ai_disabled': 'AI রিডিং সাময়িকভাবে বন্ধ আছে। কাগজটি সংরক্ষিত আছে।',
    'error.storage':
        'ফোনের স্টোরেজে সমস্যা হয়েছে। জায়গা খালি আছে কিনা দেখুন।',
    'error.database': 'আপনার তথ্য খুলতে সমস্যা হয়েছে। অ্যাপটি আবার চালু করুন।',
    'error.permission': 'এই কাজের জন্য অনুমতি প্রয়োজন।',
    'error.permission_permanent': 'অনুমতি বন্ধ করা আছে। সেটিংস থেকে চালু করুন।',
    'error.unknown': 'অপ্রত্যাশিত সমস্যা হয়েছে। আবার চেষ্টা করুন।',

    // Update
    'update.title': 'নতুন সংস্করণ এসেছে',
    'update.message': 'কাগজ ব্যবহার চালিয়ে যেতে অ্যাপটি আপডেট করুন।',
    'update.message_version':
        'নতুন সংস্করণ @version পাওয়া যাচ্ছে। চালিয়ে যেতে আপডেট করুন।',
    'update.button': 'আপডেট করুন',

    // Paper types
    'paper_type.bill': 'বিল',
    'paper_type.ticket': 'টিকিট',
    'paper_type.nid': 'জাতীয় পরিচয়পত্র',
    'paper_type.warranty': 'ওয়ারেন্টি',
    'paper_type.receipt': 'রসিদ',
    'paper_type.schoolNotice': 'স্কুলের নোটিশ',
    'paper_type.deed': 'দলিল',
    'paper_type.prescription': 'প্রেসক্রিপশন',
    'paper_type.other': 'অন্যান্য',

    // AI status
    'ai_status.none': 'AI রিডিং হয়নি',
    'ai_status.pending': 'AI রিডিং অপেক্ষায়',
    'ai_status.processing': 'AI পড়ছে…',
    'ai_status.done': 'AI পড়া শেষ',
    'ai_status.failed': 'AI পড়তে পারেনি',
    'ai_status.waitingQuota': 'AI রিডিং অপেক্ষায় (মাসিক সীমা)',

    // Splash
    'splash.db_error_title': 'আপনার কাগজের ভান্ডার খোলা যায়নি',

    // Onboarding — common
    'onboarding.next': 'পরবর্তী',
    'onboarding.back': 'পেছনে',
    'onboarding.step_of': 'ধাপ @current / @total',

    // Onboarding — language
    'onboarding.language_title': 'ভাষা বেছে নিন',
    'onboarding.language_subtitle': 'পরে সেটিংস থেকে বদলাতে পারবেন।',

    // Onboarding — intro
    'onboarding.intro_title': 'কাগজ যা করে',
    'onboarding.intro_capture_title': 'ছবি তুলুন বা শেয়ার করুন',
    'onboarding.intro_capture_body':
        'বিল, টিকিট, NID, ওয়ারেন্টি, রসিদ, স্কুলের নোটিশ, দলিল — যেকোনো কাগজ।',
    'onboarding.intro_ai_title': 'AI পড়ে নেয়',
    'onboarding.intro_ai_body':
        'তারিখ, টাকার পরিমাণ, নম্বর — দরকারি তথ্য নিজে থেকেই বের হয়ে আসে।',
    'onboarding.intro_remind_title': 'মনে করিয়ে দেয়, খুঁজে দেয়',
    'onboarding.intro_remind_body':
        'বিল দেওয়ার শেষ তারিখের আগে রিমাইন্ডার, আর যেকোনো কাগজ সেকেন্ডে খুঁজে পাওয়া।',

    // Onboarding — privacy
    'privacy.title': 'আপনার তথ্য, আপনার কাছেই',
    'privacy.on_device':
        'আপনার কাগজ এই ফোনেই এনক্রিপ্ট করে রাখা হয়। কাগজের কোনো নিজস্ব সার্ভার নেই।',
    'privacy.gemini':
        'AI দিয়ে পড়ার জন্য কাগজের ছবি Google-এর Gemini-তে পাঠানো হয়। Google এই ছবি তাদের AI মডেল প্রশিক্ষণে ব্যবহার করে না।',
    'privacy.drive':
        'Google Drive-এ ব্যাকআপ ঐচ্ছিক, এবং তাও এনক্রিপ্ট করা থাকে।',
    'privacy.delete': 'যেকোনো সময় সব তথ্য মুছে ফেলতে পারবেন।',
    'privacy.age_confirm': 'আমার বয়স ১৮ বছর বা তার বেশি',
    'privacy.age_required': 'চালিয়ে যেতে বয়স নিশ্চিত করুন।',

    // Onboarding — notifications
    'notification.title': 'সময়মতো মনে করিয়ে দেব',
    'notification.body':
        'বিল দেওয়ার শেষ তারিখ, ওয়ারেন্টি শেষ হওয়া বা নবায়নের আগে আপনাকে জানাতে নোটিফিকেশনের অনুমতি দরকার।',
    'notification.allow': 'অনুমতি দিন',
    'notification.not_now': 'এখন না',
    'notification.granted': 'নোটিফিকেশন চালু হয়েছে',
    'notification.denied': 'ঠিক আছে, পরে সেটিংস থেকে চালু করতে পারবেন।',
    'notification.open_settings': 'সেটিংস খুলুন',
    'notification.start': 'শুরু করুন',

    // Vault (placeholder until phase 6)
    'vault.title': 'আমার কাগজ',
    'vault.empty_title': 'এখনো কোনো কাগজ নেই',
    'vault.empty_message': 'প্রথম কাগজের ছবি তুলুন — বাকিটা কাগজ সামলাবে।',
  };

  static const Map<String, String> enStrings = {
    // App
    'app.name': 'Kagoj',
    'app.tagline': 'All your papers, in one place',

    // Common
    'common.ok': 'OK',
    'common.cancel': 'Cancel',
    'common.retry': 'Try again',
    'common.save': 'Save',
    'common.delete': 'Delete',
    'common.edit': 'Edit',
    'common.close': 'Close',
    'common.continue': 'Continue',
    'common.loading': 'Loading…',
    'common.language': 'Language',
    'common.theme': 'Theme',
    'common.bangla': 'বাংলা',
    'common.english': 'English',

    // Theme
    'theme.system': 'System default',
    'theme.light': 'Light',
    'theme.dark': 'Dark',

    // States
    'state.empty_title': 'Nothing here yet',
    'state.empty_message': 'Things you add will show up here.',
    'state.error_title': 'Something went wrong',
    'state.offline_title': 'No internet connection',
    'state.offline_message':
        'Your papers are safe on this phone. Pending work will finish automatically when you are back online.',
    'state.offline_banner': 'Offline — will sync when connected',
    'state.back_online': 'Back online',

    // Errors
    'error.offline': 'No internet connection.',
    'error.network': 'Could not reach the server. Please try again shortly.',
    'error.quota_user':
        'Free AI readings for this month are used up. The paper is saved and will be read next month or when you upgrade.',
    'error.quota_service':
        'AI is busy right now. The paper is saved and will be read automatically a bit later.',
    'error.ai_safety':
        'This paper could not be read by AI. You can enter the details yourself.',
    'error.ai_invalid':
        'AI could not read this properly. It will retry, or you can enter the details yourself.',
    'error.ai_disabled':
        'AI reading is temporarily paused. The paper is saved.',
    'error.storage': 'Phone storage problem. Check that you have free space.',
    'error.database': 'Could not open your data. Please restart the app.',
    'error.permission': 'Permission is needed for this.',
    'error.permission_permanent':
        'Permission is turned off. Enable it from Settings.',
    'error.unknown': 'Something unexpected happened. Please try again.',

    // Update
    'update.title': 'Update available',
    'update.message': 'Please update Kagoj to keep using it.',
    'update.message_version':
        'Version @version is available. Update to continue.',
    'update.button': 'Update',

    // Paper types
    'paper_type.bill': 'Bill',
    'paper_type.ticket': 'Ticket',
    'paper_type.nid': 'National ID',
    'paper_type.warranty': 'Warranty',
    'paper_type.receipt': 'Receipt',
    'paper_type.schoolNotice': 'School notice',
    'paper_type.deed': 'Deed',
    'paper_type.prescription': 'Prescription',
    'paper_type.other': 'Other',

    // AI status
    'ai_status.none': 'Not read by AI',
    'ai_status.pending': 'AI reading pending',
    'ai_status.processing': 'AI is reading…',
    'ai_status.done': 'Read by AI',
    'ai_status.failed': 'AI could not read',
    'ai_status.waitingQuota': 'AI reading waiting (monthly limit)',

    // Splash
    'splash.db_error_title': 'Could not open your paper vault',

    // Onboarding — common
    'onboarding.next': 'Next',
    'onboarding.back': 'Back',
    'onboarding.step_of': 'Step @current of @total',

    // Onboarding — language
    'onboarding.language_title': 'Choose your language',
    'onboarding.language_subtitle': 'You can change this later in Settings.',

    // Onboarding — intro
    'onboarding.intro_title': 'What Kagoj does',
    'onboarding.intro_capture_title': 'Snap or share',
    'onboarding.intro_capture_body':
        'Bills, tickets, NID, warranties, receipts, school notices, deeds — any paper.',
    'onboarding.intro_ai_title': 'AI reads it',
    'onboarding.intro_ai_body':
        'Dates, amounts and numbers are pulled out for you automatically.',
    'onboarding.intro_remind_title': 'Reminds you, finds it fast',
    'onboarding.intro_remind_body':
        'Reminders before due dates, and any paper found in seconds.',

    // Onboarding — privacy
    'privacy.title': 'Your data stays yours',
    'privacy.on_device':
        'Your papers are stored encrypted on this phone. Kagoj has no server of its own.',
    'privacy.gemini':
        "For AI reading, the paper's image is sent to Google's Gemini. Google does not use it to train its AI models.",
    'privacy.drive': 'Google Drive backup is optional, and encrypted too.',
    'privacy.delete': 'You can delete all your data at any time.',
    'privacy.age_confirm': 'I am 18 years or older',
    'privacy.age_required': 'Please confirm your age to continue.',

    // Onboarding — notifications
    'notification.title': 'Reminders on time',
    'notification.body':
        'Kagoj needs notification permission to remind you before bill due dates, warranty expiry and renewals.',
    'notification.allow': 'Allow',
    'notification.not_now': 'Not now',
    'notification.granted': 'Notifications are on',
    'notification.denied':
        'No problem — you can turn them on later in Settings.',
    'notification.open_settings': 'Open settings',
    'notification.start': 'Get started',

    // Vault (placeholder until phase 6)
    'vault.title': 'My papers',
    'vault.empty_title': 'No papers yet',
    'vault.empty_message':
        'Snap your first paper — Kagoj takes care of the rest.',
  };
}
