import 'package:get/get.dart';

/// All UI strings, Bangla-first. Every key MUST exist in both maps —
/// `test/core/translations_parity_test.dart` enforces it.
class AppTranslations extends Translations {
  static const String bn = 'bn';
  static const String en = 'en';
  static const List<String> supportedLanguages = [bn, en];

  @override
  Map<String, Map<String, String>> get keys => {bn: bnStrings, en: enStrings};

  /// `.tr` without GetX — for the WorkManager isolate (no GetMaterialApp).
  /// Falls back to Bangla, then to the key.
  static String text(
    String lang,
    String key, [
    Map<String, String> params = const {},
  ]) {
    var s = (lang == en ? enStrings : bnStrings)[key] ?? bnStrings[key] ?? key;
    params.forEach((k, v) => s = s.replaceAll('@$k', v));
    return s;
  }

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
    'error.ai_rejected':
        'এই কাগজটি AI রিডিংয়ের জন্য পাঠানো গেল না। আপনি নিজে তথ্য লিখে রাখতে পারেন।',
    'error.auth':
        'সার্ভারে যাচাই করা যায়নি। কাগজটি সংরক্ষিত আছে, একটু পরে আবার চেষ্টা করা হবে।',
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
        'আপনার কাগজ এই ফোনেই এনক্রিপ্ট করে রাখা হয়, কোনো সার্ভারে নয়।',
    'privacy.ai':
        'AI দিয়ে পড়ার জন্য কাগজের ছবির একটি ছোট কপি আমাদের নিরাপদ সার্ভারে পাঠানো হয়। সার্ভার ছবিটি রেখে দেয় না, আর আপনার কাগজ দিয়ে কোনো AI মডেল প্রশিক্ষণ দেওয়া হয় না।',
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

    // Vault
    'vault.title': 'আমার কাগজ',
    'vault.empty_title': 'এখনো কোনো কাগজ নেই',
    'vault.empty_message': 'প্রথম কাগজের ছবি তুলুন — বাকিটা কাগজ সামলাবে।',
    'vault.untitled': 'নামহীন কাগজ',
    'vault.pages': '@count পাতা',
    'vault.retry_ai': 'আবার চেষ্টা',
    'vault.fill_manually': 'নিজে লিখুন',
    'vault.search_hint': 'কাগজ খুঁজুন — নাম, প্রতিষ্ঠান, নম্বর…',
    'vault.search_clear': 'খোঁজা মুছুন',
    'vault.filter_all': 'সব',
    'vault.filter_favorites': 'প্রিয়',
    'vault.no_results_title': 'কিছু পাওয়া যায়নি',
    'vault.no_results_message': 'অন্য শব্দ দিয়ে খুঁজুন বা ফিল্টার বদলান।',
    'vault.clear_filters': 'ফিল্টার মুছুন',
    'vault.layout_grid': 'গ্রিড আকারে দেখুন',
    'vault.layout_list': 'তালিকা আকারে দেখুন',
    'vault.favorite_add': 'প্রিয়তে রাখুন',
    'vault.favorite_remove': 'প্রিয় থেকে সরান',

    // Paper
    'paper.not_found': 'কাগজটি পাওয়া যায়নি',
    'paper.issuer': 'প্রতিষ্ঠান',
    'paper.document_date': 'কাগজের তারিখ',
    'paper.amount': 'টাকার পরিমাণ',
    'paper.added_on': 'যোগ করা হয়েছে',
    'paper.details': 'তথ্য',
    'paper.no_details': 'এখনো কোনো তথ্য নেই।',
    'paper.page_of': 'পাতা @page / @count',
    'paper.pdf_label': 'PDF · @pages',
    'paper.delete': 'কাগজটি মুছুন',
    'paper.delete_title': 'কাগজটি মুছে ফেলবেন?',
    'paper.delete_message':
        'ছবি, তথ্য ও রিমাইন্ডার এই ফোন থেকে মুছে যাবে। এটি ফেরানো যাবে না।',
    'paper.deleted': 'কাগজটি মুছে ফেলা হয়েছে',
    'paper.edit.heading': 'তথ্য সম্পাদনা',
    'paper.edit.intro_failed':
        'AI এই কাগজটি পড়তে পারেনি। দরকারি তথ্যগুলো নিজে লিখে রাখুন — খোঁজার সময় এগুলোও পাওয়া যাবে।',
    'paper.edit.type': 'কাগজের ধরন',
    'paper.edit.title': 'কাগজের নাম',
    'paper.edit.add_field': 'আরও তথ্য যোগ করুন',
    'paper.edit.remove_field': 'এই তথ্য মুছুন',
    'paper.edit.field_label': 'কী (যেমন: শেষ তারিখ)',
    'paper.edit.field_value': 'মান',
    'paper.edit.clear_date': 'তারিখ মুছুন',
    'paper.edit.saved': 'তথ্য সংরক্ষিত হয়েছে',
    'paper.edit.err_value_required': 'প্রতিটি তথ্যের মান লিখুন।',
    'paper.edit.err_amount': 'টাকার পরিমাণ শুধু সংখ্যায় লিখুন।',
    'paper.edit.discard_title': 'পরিবর্তনগুলো বাদ দেবেন?',
    'paper.edit.discard_message': 'সংরক্ষণ না করা পরিবর্তন হারিয়ে যাবে।',
    'paper.edit.discard': 'বাদ দিন',
    'viewer.open': 'বড় করে দেখুন',
    'vault.select_paper': 'বিস্তারিত দেখতে একটি কাগজ বেছে নিন',

    // Reminders
    'reminder.section': 'রিমাইন্ডার',
    'reminder.none': 'এই কাগজের কোনো রিমাইন্ডার নেই।',
    'reminder.add': 'রিমাইন্ডার যোগ করুন',
    'reminder.edit': 'রিমাইন্ডার বদলান',
    'reminder.remind_me': 'মনে করিয়ে দিন',
    'reminder.field_title': 'কী মনে করাবে',
    'reminder.pick_date': 'শেষ তারিখ বেছে নিন',
    'reminder.due_on': 'শেষ তারিখ @date',
    'reminder.notify': 'কখন জানাবে',
    'reminder.lead_same_day': 'ওই দিনই',
    'reminder.lead_days': '@count দিন আগে',
    'reminder.notify_on': 'জানাবে @date, @time',
    'reminder.repeat': 'পুনরাবৃত্তি',
    'reminder.repeat_none': 'একবারই',
    'reminder.repeat_monthly': 'প্রতি মাসে',
    'reminder.repeat_yearly': 'প্রতি বছর',
    'reminder.delete_title': 'রিমাইন্ডারটি মুছবেন?',
    'reminder.err_title': 'কী মনে করাবে তা লিখুন।',
    'reminder.err_date': 'শেষ তারিখ বেছে নিন।',
    'reminder.err_past':
        'জানানোর সময়টি পেরিয়ে গেছে — পরের কোনো সময় বেছে নিন।',
    'reminder.channel_name': 'রিমাইন্ডার',
    'reminder.channel_desc':
        'বিল, মেয়াদ ও অন্যান্য শেষ তারিখের আগে মনে করিয়ে দেয়',
    'reminder.notif_default_title': 'কাগজের রিমাইন্ডার',
    'reminder.notif_off':
        'নোটিফিকেশন বন্ধ — রিমাইন্ডার সময়মতো জানানো যাবে না।',
    'reminder.notif_turn_on': 'চালু করুন',
    'reminder.upcoming_title': 'আসন্ন রিমাইন্ডার',
    'reminder.upcoming_empty_title': 'কোনো রিমাইন্ডার নেই',
    'reminder.upcoming_empty_message':
        'বিল বা কাগজে শেষ তারিখ থাকলে কাগজ নিজেই রিমাইন্ডার বানাবে। কোনো কাগজ খুলে নিজেও যোগ করতে পারেন।',
    'reminder.section_overdue': 'সময় পেরিয়ে গেছে',
    'reminder.section_today': 'আজ',
    'reminder.section_week': 'আগামী ৭ দিন',
    'reminder.section_later': 'পরে',
    'reminder.marked_done': 'সম্পন্ন হিসেবে চিহ্নিত',
    'reminder.undo': 'ফিরিয়ে নিন',

    'value_type.text': 'লেখা',
    'value_type.date': 'তারিখ',
    'value_type.amount': 'টাকা',
    'value_type.phone': 'ফোন নম্বর',
    'value_type.idNumber': 'আইডি নম্বর',
    'value_type.number': 'সংখ্যা',
    'value_type.address': 'ঠিকানা',

    // Capture
    'capture.add': 'কাগজ যোগ করুন',
    'capture.scan': 'স্ক্যান করুন',
    'capture.scan_hint': 'ক্যামেরা দিয়ে — কিনারা নিজে থেকেই কেটে নেবে',
    'capture.gallery': 'গ্যালারি থেকে',
    'capture.gallery_hint': 'একসাথে কয়েকটি ছবি বাছাই করুন',
    'capture.pdf': 'PDF ফাইল',
    'capture.pdf_hint': 'ফোনে রাখা PDF বেছে নিন',
    'capture.review_title': 'দেখে নিয়ে সংরক্ষণ করুন',
    'capture.add_more': 'আরও পাতা',
    'capture.add_more_camera': 'ক্যামেরা',
    'capture.add_more_gallery': 'গ্যালারি',
    'capture.remove_page': 'পাতা সরান',
    'capture.page_n': 'পাতা @n',
    'capture.save': 'সংরক্ষণ করুন',
    'capture.saving': 'সংরক্ষণ হচ্ছে…',
    'capture.saved': 'সংরক্ষিত — AI পড়ে নেবে',
    'capture.discard_title': 'বাদ দেবেন?',
    'capture.discard_message': 'এই পাতাগুলো এখনো সংরক্ষণ হয়নি।',
    'capture.discard': 'বাদ দিন',
    'capture.keep_editing': 'থাকুন',
    'capture.empty': 'কোনো পাতা নেই। ছবি বা PDF যোগ করুন।',
    'capture.too_many_pages': 'একটি কাগজে সর্বোচ্চ @max পাতা রাখা যায়।',
    'capture.pdf_too_large': 'PDF সর্বোচ্চ @max MB হতে পারে।',
    'capture.pdf_alone':
        'PDF আলাদা একটি কাগজ হিসেবে সংরক্ষণ করুন — ছবির সাথে মেশানো যায় না।',
    'capture.pdf_unreadable':
        'PDF ফাইলটি খোলা যাচ্ছে না। পাসওয়ার্ড দেওয়া বা নষ্ট ফাইল হতে পারে।',
    'capture.unsupported': 'এই ধরনের ফাইল রাখা যায় না — ছবি বা PDF দিন।',
    'capture.scanner_unavailable':
        'স্ক্যানার চালু হয়নি, সাধারণ ক্যামেরা খোলা হচ্ছে।',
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
    'error.ai_rejected':
        'This paper could not be sent for AI reading. You can enter the details yourself.',
    'error.auth':
        'Could not verify with the server. The paper is saved and will be retried shortly.',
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
        'Your papers are stored encrypted on this phone, not on a server.',
    'privacy.ai':
        "For AI reading, a small copy of the paper's image is sent to our secure server. The server doesn't keep it, and your papers are never used to train AI models.",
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

    // Vault
    'vault.title': 'My papers',
    'vault.empty_title': 'No papers yet',
    'vault.empty_message':
        'Snap your first paper — Kagoj takes care of the rest.',
    'vault.untitled': 'Untitled paper',
    'vault.pages': '@count pages',
    'vault.retry_ai': 'Try again',
    'vault.fill_manually': 'Fill in yourself',
    'vault.search_hint': 'Search papers — name, issuer, number…',
    'vault.search_clear': 'Clear search',
    'vault.filter_all': 'All',
    'vault.filter_favorites': 'Favourites',
    'vault.no_results_title': 'Nothing found',
    'vault.no_results_message': 'Try other words or change the filters.',
    'vault.clear_filters': 'Clear filters',
    'vault.layout_grid': 'Show as grid',
    'vault.layout_list': 'Show as list',
    'vault.favorite_add': 'Add to favourites',
    'vault.favorite_remove': 'Remove from favourites',

    // Paper
    'paper.not_found': 'Paper not found',
    'paper.issuer': 'Issuer',
    'paper.document_date': 'Paper date',
    'paper.amount': 'Amount',
    'paper.added_on': 'Added on',
    'paper.details': 'Details',
    'paper.no_details': 'No details yet.',
    'paper.page_of': 'Page @page of @count',
    'paper.pdf_label': 'PDF · @pages',
    'paper.delete': 'Delete paper',
    'paper.delete_title': 'Delete this paper?',
    'paper.delete_message':
        'Its images, details and reminders will be removed from this phone. This cannot be undone.',
    'paper.deleted': 'Paper deleted',
    'paper.edit.heading': 'Edit details',
    'paper.edit.intro_failed':
        "AI couldn't read this paper. Type in the details you need — search finds them too.",
    'paper.edit.type': 'Paper type',
    'paper.edit.title': 'Paper name',
    'paper.edit.add_field': 'Add a detail',
    'paper.edit.remove_field': 'Remove this detail',
    'paper.edit.field_label': 'Name (e.g. Due date)',
    'paper.edit.field_value': 'Value',
    'paper.edit.clear_date': 'Clear date',
    'paper.edit.saved': 'Details saved',
    'paper.edit.err_value_required': 'Enter a value for every detail.',
    'paper.edit.err_amount': 'Enter the amount as a number.',
    'paper.edit.discard_title': 'Discard changes?',
    'paper.edit.discard_message': 'Changes you have not saved will be lost.',
    'paper.edit.discard': 'Discard',
    'viewer.open': 'View full screen',
    'vault.select_paper': 'Pick a paper to see its details',

    // Reminders
    'reminder.section': 'Reminders',
    'reminder.none': 'No reminders for this paper.',
    'reminder.add': 'Add reminder',
    'reminder.edit': 'Edit reminder',
    'reminder.remind_me': 'Remind me',
    'reminder.field_title': 'Remind me to',
    'reminder.pick_date': 'Pick the due date',
    'reminder.due_on': 'Due @date',
    'reminder.notify': 'Notify',
    'reminder.lead_same_day': 'On the day',
    'reminder.lead_days': '@count days before',
    'reminder.notify_on': 'Notifies @date, @time',
    'reminder.repeat': 'Repeat',
    'reminder.repeat_none': 'Once',
    'reminder.repeat_monthly': 'Every month',
    'reminder.repeat_yearly': 'Every year',
    'reminder.delete_title': 'Delete this reminder?',
    'reminder.err_title': 'Enter what to be reminded about.',
    'reminder.err_date': 'Pick the due date.',
    'reminder.err_past': 'That time has already passed — pick a later one.',
    'reminder.channel_name': 'Reminders',
    'reminder.channel_desc': 'Before bills, expiries and other due dates',
    'reminder.notif_default_title': 'Paper reminder',
    'reminder.notif_off': "Notifications are off — reminders can't reach you.",
    'reminder.notif_turn_on': 'Turn on',
    'reminder.upcoming_title': 'Upcoming reminders',
    'reminder.upcoming_empty_title': 'No reminders',
    'reminder.upcoming_empty_message':
        'Kagoj adds reminders for bills and papers with due dates. You can also add one from any paper.',
    'reminder.section_overdue': 'Overdue',
    'reminder.section_today': 'Today',
    'reminder.section_week': 'Next 7 days',
    'reminder.section_later': 'Later',
    'reminder.marked_done': 'Marked as done',
    'reminder.undo': 'Undo',

    'value_type.text': 'Text',
    'value_type.date': 'Date',
    'value_type.amount': 'Amount (Tk)',
    'value_type.phone': 'Phone number',
    'value_type.idNumber': 'ID number',
    'value_type.number': 'Number',
    'value_type.address': 'Address',

    // Capture
    'capture.add': 'Add paper',
    'capture.scan': 'Scan',
    'capture.scan_hint': 'With the camera — edges are cropped automatically',
    'capture.gallery': 'From gallery',
    'capture.gallery_hint': 'Pick several photos at once',
    'capture.pdf': 'PDF file',
    'capture.pdf_hint': 'Choose a PDF on your phone',
    'capture.review_title': 'Review and save',
    'capture.add_more': 'Add pages',
    'capture.add_more_camera': 'Camera',
    'capture.add_more_gallery': 'Gallery',
    'capture.remove_page': 'Remove page',
    'capture.page_n': 'Page @n',
    'capture.save': 'Save',
    'capture.saving': 'Saving…',
    'capture.saved': 'Saved — AI will read it',
    'capture.discard_title': 'Discard?',
    'capture.discard_message': 'These pages have not been saved yet.',
    'capture.discard': 'Discard',
    'capture.keep_editing': 'Keep editing',
    'capture.empty': 'No pages. Add a photo or a PDF.',
    'capture.too_many_pages': 'A paper can have at most @max pages.',
    'capture.pdf_too_large': 'A PDF can be at most @max MB.',
    'capture.pdf_alone':
        'Save a PDF as its own paper — it cannot be mixed with photos.',
    'capture.pdf_unreadable':
        'This PDF cannot be opened. It may be password-protected or damaged.',
    'capture.unsupported':
        'This kind of file cannot be saved — use a photo or a PDF.',
    'capture.scanner_unavailable':
        'The scanner did not start, opening the regular camera.',
  };
}
