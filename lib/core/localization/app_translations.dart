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

    // Foundation preview (temporary home until phase 3)
    'preview.title': 'কাগজ — ভিত্তি প্রস্তুত',
    'preview.states': 'স্ক্রিনের অবস্থা',
    'preview.sample_number': 'নমুনা সংখ্যা',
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

    // Foundation preview (temporary home until phase 3)
    'preview.title': 'Kagoj — foundation ready',
    'preview.states': 'Screen states',
    'preview.sample_number': 'Sample number',
  };
}
