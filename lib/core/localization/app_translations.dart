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
    'ask.title': 'প্রশ্ন করুন',
    'ask.hint': 'আপনার কাগজ নিয়ে প্রশ্ন লিখুন…',
    'ask.send': 'পাঠান',
    'ask.clear': 'কথোপকথন মুছুন',
    'ask.intro_title': 'আপনার কাগজ নিয়ে জিজ্ঞেস করুন',
    'ask.intro_message':
        'উত্তর আসে ফোনে রাখা আপনার কাগজ থেকেই — ইন্টারনেট লাগে না।',
    'ask.suggest_due': 'বিদ্যুৎ বিল কবে দিতে হবে?',
    'ask.suggest_week': 'এই সপ্তাহে কী দিতে হবে?',
    'ask.suggest_total': 'এই বছর বিলে মোট কত খরচ?',
    'ask.suggest_nid': 'আমার এনআইডি নম্বর',
    'ask.suggest_warranty': 'ওয়ারেন্টি কবে শেষ?',
    'ask.not_found': 'আপনার কাগজে এর উত্তর খুঁজে পাইনি।',
    'ask.ai_button': 'AI-কে জিজ্ঞেস করুন',
    'ask.ai_note':
        'প্রশ্ন আর মিলে যাওয়া কাগজের লেখা তথ্য যাবে, ছবি নয় · মাসে @nটি প্রশ্ন ফ্রি',
    'ask.ai_offline': 'AI-কে জিজ্ঞেস করতে ইন্টারনেট লাগবে।',
    'ask.thinking': 'AI উত্তর খুঁজছে…',
    'ask.badge_local': 'আপনার কাগজ থেকে',
    'ask.badge_ai': 'AI-র উত্তর — কাগজ দেখে মিলিয়ে নিন',
    'ask.consent_title': 'AI-কে কী পাঠানো হবে',
    'ask.consent_question': 'আপনার প্রশ্ন।',
    'ask.consent_papers':
        'প্রশ্নের সাথে মেলে এমন সর্বোচ্চ ৮টি কাগজের নাম, তারিখ ও লেখা তথ্য।',
    'ask.consent_masked':
        'এনআইডি, অ্যাকাউন্ট, কার্ড বা ফোন নম্বর ঢাকা থাকে — শুধু শেষ ৪ অঙ্ক যায়।',
    'ask.consent_never': 'ছবি, ফাইল আর প্রেসক্রিপশন কখনো যায় না।',
    'ask.consent_not_stored':
        'কাগজ সার্ভারে আপনার প্রশ্ন বা কাগজের তথ্য জমা রাখে না।',
    'ask.consent_ok': 'বুঝেছি, পাঠান',
    'ask.err_offline': 'ইন্টারনেট নেই — সংযোগ পেলে আবার চেষ্টা করুন।',
    'ask.err_quota': 'এ মাসের ফ্রি AI প্রশ্ন শেষ হয়ে গেছে।',
    'ask.err_quota_until':
        'এ মাসের ফ্রি AI প্রশ্ন শেষ — @date থেকে আবার করা যাবে।',
    'ask.err_busy': 'AI এখন ব্যস্ত — একটু পরে আবার চেষ্টা করুন।',
    'ask.err_ai_off': 'AI এই মুহূর্তে বন্ধ আছে।',
    'ask.err_safety': 'এই প্রশ্নের উত্তর AI দিতে পারেনি।',
    'ask.err_failed': 'উত্তর আনা যায়নি — আবার চেষ্টা করুন।',
    'ask.a.due': '@paper — শেষ তারিখ @date (@status)',
    'ask.a.days_left': '@n দিন বাকি',
    'ask.a.today': 'আজই',
    'ask.a.passed': 'পেরিয়ে গেছে',
    'ask.a.amount': '@paper — @amount',
    'ask.a.amount_dated': '@paper — @amount (@date)',
    'ask.a.total': '@period মোট @amount (@nটি কাগজ)',
    'ask.a.total_all': 'সব মিলিয়ে মোট @amount (@nটি কাগজ)',
    'ask.a.upcoming': '@period @nটি রিমাইন্ডার',
    'ask.a.upcoming_none': '@period কোনো রিমাইন্ডার নেই।',
    'ask.a.upcoming_line': '@title — @date@status',
    'ask.a.number': '@paper — @label: @value',
    'ask.a.found': '@nটি কাগজ পাওয়া গেছে',
    'ask.a.more': 'আরও @nটি',
    'ask.period.today': 'আজ',
    'ask.period.thisWeek': 'আগামী ৭ দিনে',
    'ask.period.thisMonth': 'এই মাসে',
    'ask.period.lastMonth': 'গত মাসে',
    'ask.period.thisYear': 'এই বছর',
    'ask.period.lastYear': 'গত বছর',
    'premium.title': 'কাগজ প্রিমিয়াম',
    'premium.tagline': 'সব কাগজ AI দিয়ে পড়ে নিন — মাসের সীমার অপেক্ষা ছাড়াই',
    'premium.benefit_reads':
        'প্রতি মাসে @nটি পর্যন্ত কাগজ AI দিয়ে পড়া (ফ্রিতে @freeটি)',
    'premium.benefit_asks':
        'প্রতি মাসে @nটি পর্যন্ত AI প্রশ্ন (ফ্রিতে @freeটি)',
    'premium.benefit_now': 'অপেক্ষায় থাকা কাগজগুলো সাথে সাথে পড়া হবে',
    'premium.benefit_free_forever':
        'কাগজ সেভ, খোঁজা আর রিমাইন্ডার সবসময় ফ্রি — আপনার তথ্য কখনো আটকে থাকবে না',
    'premium.monthly': 'মাসিক',
    'premium.yearly': 'বাৎসরিক',
    'premium.per_month': ' /মাস',
    'premium.per_year': ' /বছর',
    'premium.save': '@pct% সাশ্রয়',
    'premium.subscribe': 'সাবস্ক্রাইব করুন',
    'premium.verifying': 'যাচাই করা হচ্ছে…',
    'premium.restore': 'আগের কেনা ফিরিয়ে আনুন',
    'premium.legal':
        'সাবস্ক্রিপশন নিজে থেকে নবায়ন হয়। Google Play-এর সাবস্ক্রিপশন থেকে যেকোনো সময় বাতিল করতে পারবেন; বাতিল করলেও পরিশোধিত মেয়াদ শেষ পর্যন্ত প্রিমিয়াম থাকবে।',
    'premium.unavailable':
        'এই মুহূর্তে প্রিমিয়াম কেনা যাচ্ছে না। একটু পরে আবার চেষ্টা করুন।',
    'premium.ios_soon': 'আইফোনে প্রিমিয়াম শিগগিরই আসছে।',
    'premium.active_title': 'আপনি প্রিমিয়াম ব্যবহার করছেন',
    'premium.active_until': 'মেয়াদ: @date পর্যন্ত',
    'premium.renews': 'নিজে থেকে নবায়ন হবে',
    'premium.not_renewing': 'নবায়ন বন্ধ — মেয়াদ শেষে ফ্রি প্ল্যানে ফিরবে',
    'premium.manage': 'সাবস্ক্রিপশন পরিচালনা',
    'premium.usage_title': 'এ মাসের ব্যবহার',
    'premium.usage_reads': 'AI রিডিং: @used / @limit',
    'premium.usage_asks': 'AI প্রশ্ন: @used / @limit',
    'premium.upgrade': 'প্রিমিয়াম নিন',
    'premium.banner':
        '@nটি কাগজ AI রিডিংয়ের অপেক্ষায় — এ মাসের ফ্রি সীমা শেষ',
    'premium.sheet_title': 'এ মাসের ফ্রি AI রিডিং শেষ',
    'premium.sheet_body':
        'চিন্তা নেই — কাগজটি সেভ হয়েছে, খোঁজাও যাবে। আগামী মাসের ১ তারিখে AI নিজেই পড়ে নেবে, অথবা প্রিমিয়াম নিলে এখনই পড়া হবে।',
    'premium.sheet_later': 'পরে',
    'premium.pending':
        'পেমেন্ট প্রক্রিয়াধীন — সম্পন্ন হলেই প্রিমিয়াম চালু হবে।',
    'premium.welcome': 'প্রিমিয়ামে স্বাগতম! অপেক্ষার কাগজগুলো এখন পড়া হচ্ছে।',
    'premium.restore_none':
        'এই Google অ্যাকাউন্টে কোনো সক্রিয় সাবস্ক্রিপশন পাওয়া যায়নি।',
    'premium.err_store': 'কেনা সম্পন্ন হয়নি — আবার চেষ্টা করুন।',
    'premium.err_invalid':
        'এই কেনাটি যাচাই করা যায়নি। টাকা কাটা হয়ে থাকলে Google Play নিজে থেকে ফেরত দেবে।',
    'premium.err_verify_later':
        'কেনা হয়েছে, কিন্তু এখন যাচাই করা যায়নি। ইন্টারনেট পেলে অ্যাপ আবার যাচাই করবে।',
    'premium.err_not_active': 'এই সাবস্ক্রিপশনের মেয়াদ শেষ বা এটি স্থগিত আছে।',
    // Settings (phase 12)
    'settings.title': 'সেটিংস',
    'settings.appearance': 'দেখতে কেমন',
    'settings.language': 'ভাষা',
    'settings.theme': 'থিম',
    'settings.theme_system': 'ফোনের মতো',
    'settings.theme_light': 'লাইট',
    'settings.theme_dark': 'ডার্ক',
    'settings.security': 'নিরাপত্তা',
    'settings.lock': 'অ্যাপ লক',
    'settings.lock_sub': 'খুলতে পিন বা আঙুলের ছাপ লাগবে',
    'settings.change_pin': 'পিন বদলান',
    'settings.biometric': 'আঙুলের ছাপ / ফেস দিয়ে খোলা',
    'settings.lock_after': 'লক হবে',
    'settings.lock_now': 'সাথে সাথে',
    'settings.lock_seconds': '@n সেকেন্ড পর',
    'settings.lock_minutes': '@n মিনিট পর',
    'settings.premium': 'প্রিমিয়াম',
    'settings.premium_active': 'কাগজ প্রিমিয়াম চালু',
    'settings.premium_free': 'ফ্রি প্ল্যান',
    'settings.premium_sub': 'বেশি AI রিডিং ও প্রশ্ন',
    'settings.notifications': 'নোটিফিকেশন',
    'settings.notifications_reminders': 'রিমাইন্ডার নোটিফিকেশন',
    'settings.notif_on': 'চালু আছে',
    'settings.notif_off': 'বন্ধ — রিমাইন্ডার আসবে না। চালু করতে চাপুন',
    'settings.ai': 'AI',
    'settings.ask_consent': '“AI-কে জিজ্ঞেস করুন”-এ তথ্য পাঠানোর অনুমতি',
    'settings.ask_consent_sub':
        'বন্ধ করলে পরের বার AI-কে জিজ্ঞেস করার আগে আবার অনুমতি চাওয়া হবে',
    'settings.data': 'আপনার তথ্য',
    'settings.export': 'তথ্য এক্সপোর্ট',
    'settings.export_sub': 'সব কাগজ ও তথ্য একটি ZIP ফাইলে',
    'settings.export_body':
        'সব কাগজের মূল ছবি/PDF, একটি স্প্রেডশিট (CSV) আর পুরো তথ্য (JSON) একটি ZIP ফাইলে তৈরি হবে। এরপর Drive, Files বা অন্য কোথাও সেভ বা পাঠাতে পারবেন।',
    'settings.export_warning':
        'এই ফাইল এনক্রিপ্ট করা নয় — যার কাছে ফাইলটি যাবে সে সব দেখতে পারবে। নিরাপদ জায়গায় রাখুন।',
    'settings.export_go': 'এক্সপোর্ট করুন',
    'settings.export_again': 'আবার শেয়ার করুন',
    'settings.export_progress': '@done / @totalটি কাগজ…',
    'settings.export_done': '@papersটি কাগজ, @filesটি ফাইল তৈরি হয়েছে',
    'settings.export_failed': 'এক্সপোর্ট করা যায়নি। আবার চেষ্টা করুন।',
    'settings.delete_all': 'সব তথ্য মুছে ফেলুন',
    'settings.delete_all_sub': 'এই ফোন থেকে সব কাগজ, রিমাইন্ডার ও সেটিংস',
    'settings.delete_title': 'সব তথ্য মুছে ফেলবেন?',
    'settings.delete_body':
        'সব কাগজ, ছবি, পড়া তথ্য, রিমাইন্ডার, অ্যাপ লক ও সেটিংস এই ফোন থেকে স্থায়ীভাবে মুছে যাবে। এটা ফেরানো যাবে না। দরকার হলে আগে এক্সপোর্ট করে নিন।',
    'settings.delete_kept':
        'যা থাকবে: এ মাসে কতটি AI রিডিং হয়েছে তার হিসাব আর প্রিমিয়াম সাবস্ক্রিপশন (আমাদের সার্ভারে, আপনার নাম-পরিচয় ছাড়া) — কোনো কাগজ বা তথ্য নয়।',
    'settings.delete_type': 'নিশ্চিত করতে লিখুন: মুছুন',
    'settings.delete_go': 'সব মুছে ফেলুন',
    'settings.delete_failed':
        'সবকিছু মোছা যায়নি। অ্যাপ বন্ধ করে আবার খুলে চেষ্টা করুন।',
    'settings.about': 'অ্যাপ সম্পর্কে',
    'settings.privacy': 'গোপনীয়তা নীতি',
    'settings.licenses': 'ওপেন সোর্স লাইসেন্স',
    'settings.version': 'ভার্সন',
    // App lock
    'lock.title': 'পিন দিন',
    'lock.wrong': 'ভুল পিন',
    'lock.wait': 'অনেকবার ভুল হয়েছে। @s সেকেন্ড পর আবার চেষ্টা করুন।',
    'lock.use_biometric': 'আঙুলের ছাপ দিয়ে খুলুন',
    'lock.biometric_reason': 'কাগজ খুলতে আঙুলের ছাপ দিন',
    'lock.backspace': 'মুছুন',
    'lock_setup.title': 'অ্যাপ লক',
    'lock_setup.current': 'বর্তমান পিন দিন',
    'lock_setup.create': 'নতুন পিন দিন',
    'lock_setup.confirm': 'পিনটি আবার দিন',
    'lock_setup.hint': '৪ থেকে ৬ সংখ্যা',
    'lock_setup.mismatch': 'দুটি পিন মেলেনি — আবার দিন',
    'lock_setup.warning':
        'পিন ভুলে গেলে ফেরত পাওয়ার উপায় নেই। তখন ফোনের সেটিংসে গিয়ে অ্যাপের ডেটা মুছতে হবে, এতে সব কাগজও মুছে যাবে।',
    // Export file
    'export.col_title': 'শিরোনাম',
    'export.col_type': 'ধরন',
    'export.col_issuer': 'প্রতিষ্ঠান',
    'export.col_date': 'তারিখ',
    'export.col_amount': 'টাকা',
    'export.col_currency': 'মুদ্রা',
    'export.col_favorite': 'প্রিয়',
    'export.col_fields': 'তথ্য',
    'export.col_added': 'যোগ করা হয়েছে',
    'export.col_folder': 'ফোল্ডার',
    'export.readme':
        'কাগজ অ্যাপ থেকে এক্সপোর্ট।\npapers.csv — স্প্রেডশিট (Excel / Google Sheets)।\npapers.json — সব তথ্য ও রিমাইন্ডার।\npapers/ — প্রতিটি কাগজের মূল ছবি বা PDF।\nএই ফাইল এনক্রিপ্ট করা নয়।',
    // Privacy policy
    'policy.intro':
        'কাগজ (Xpreso Lab) আপনার কাগজপত্র আপনার ফোনেই রাখে। এখানে সহজ ভাষায় লেখা আছে কোন তথ্য কোথায় যায় আর কেন। আমরা কোনো তথ্য বিক্রি করি না, বিজ্ঞাপন দেখাই না।',
    'policy.device.title': 'আপনার ফোনে যা থাকে',
    'policy.device.body':
        'কাগজের ছবি ও PDF, সেগুলো থেকে পড়া তথ্য আর রিমাইন্ডার শুধু আপনার ফোনে থাকে, এনক্রিপ্ট করা ডেটাবেসে (SQLCipher)। চাবি থাকে ফোনের সুরক্ষিত স্টোরেজে। এগুলো আমাদের কাছে জমা হয় না।',
    'policy.ai.title': 'AI দিয়ে কাগজ পড়া',
    'policy.ai.body':
        'কাগজ AI দিয়ে পড়ার সময় একটি পাতার ছোট কপি (প্রায় ১০২৪ পিক্সেল) এনক্রিপ্টেড সংযোগে আমাদের সার্ভারে (Cloudflare) যায়, সেখান থেকে AI সেবায় (Cloudflare Workers AI বা Anthropic) পাঠানো হয় এবং ফলাফল ফেরত আসে। আমরা ছবি জমা রাখি না; শুধু ব্যবহারের হিসাব রাখি (সময়, আকার, ফলাফল — ছবি বা লেখা নয়)। যে AI সেবা ব্যবহার করি তারা এই তথ্য দিয়ে মডেল ট্রেনিং করে না। চাইলে AI ছাড়াই নিজে তথ্য লিখতে পারেন।',
    'policy.ask.title': '“AI-কে জিজ্ঞেস করুন”',
    'policy.ask.body':
        'ফোনেই উত্তর পাওয়া গেলে কিছুই পাঠানো হয় না। আপনি নিজে “AI-কে জিজ্ঞেস করুন” চাপলে এবং অনুমতি দিলে শুধু আপনার প্রশ্ন আর সংশ্লিষ্ট সর্বোচ্চ ৮টি কাগজের লেখা সারাংশ যায়। ছবি যায় না, প্রেসক্রিপশন কখনো যায় না, আর আইডি-জাতীয় নম্বরের শুধু শেষ ৪ সংখ্যা দেখানো হয়। অনুমতি সেটিংসে বন্ধ করা যায়।',
    'policy.services.title': 'অ্যাপ চালাতে যা লাগে',
    'policy.services.body':
        'Google Firebase দিয়ে একটি বেনামি আইডি তৈরি হয় (নাম, ইমেইল বা ফোন নম্বর ছাড়া)। এই আইডির সাথে মাসে কতটি AI রিডিং/প্রশ্ন হলো তার হিসাব আমাদের সার্ভারে থাকে। অ্যাপ ক্র্যাশ করলে ত্রুটির তথ্য (ফোনের মডেল, অ্যান্ড্রয়েড ভার্সন, অ্যাপ ভার্সন) Firebase Crashlytics-এ যায়। রিমাইন্ডার নোটিফিকেশন ফোনেই তৈরি হয়।',
    'policy.purchases.title': 'প্রিমিয়াম কেনা',
    'policy.purchases.body':
        'পেমেন্ট পুরোপুরি Google Play করে। আমরা শুধু কেনাটি আসল কি না যাচাই করতে কেনার টোকেন, প্ল্যান আর মেয়াদ পাই — কার্ড বা পেমেন্টের তথ্য কখনো দেখি না।',
    'policy.drive.title': 'Google Drive ব্যাকআপ',
    'policy.drive.body':
        'শিগগিরই আসছে: আপনি চালু করলে তবেই এনক্রিপ্ট করা ব্যাকআপ আপনার নিজের Google Drive-এর অ্যাপের গোপন ফোল্ডারে রাখা হবে। আমরা সেটা দেখতে পারি না।',
    'policy.security.title': 'সুরক্ষা',
    'policy.security.body':
        'অ্যাপ লক (পিন / আঙুলের ছাপ) চালু করলে অ্যাপ খুলতে তা লাগবে এবং রিসেন্ট অ্যাপে অ্যাপের ছবি লুকানো থাকবে। এক্সপোর্ট করা ZIP ফাইল এনক্রিপ্ট করা নয়, তাই নিরাপদে রাখুন।',
    'policy.delete.title': 'তথ্য মুছে ফেলা',
    'policy.delete.body':
        'যেকোনো কাগজ যেকোনো সময় মুছতে পারেন। সেটিংস → সব তথ্য মুছে ফেলুন দিলে ফোন থেকে সবকিছু মুছে যায়। সার্ভারে থাকা বেনামি ব্যবহারের হিসাব মুছতে চাইলে Google Play-তে কাগজ অ্যাপের পেজে দেওয়া ঠিকানায় যোগাযোগ করুন।',
    'policy.age.title': 'বয়স',
    'policy.age.body': 'কাগজ ১৮ বছর বা তার বেশি বয়সীদের জন্য।',
    'policy.changes.title': 'নীতি বদলালে',
    'policy.changes.body':
        'এই নীতি বদলালে অ্যাপে আর Google Play পেজে জানানো হবে।',
    'policy.updated': 'সর্বশেষ হালনাগাদ: ২৩ ডিসেম্বর ২০২৬',
    'policy.open_web': 'ওয়েবে দেখুন',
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
    'ask.title': 'Ask',
    'ask.hint': 'Ask about your papers…',
    'ask.send': 'Send',
    'ask.clear': 'Clear conversation',
    'ask.intro_title': 'Ask about your papers',
    'ask.intro_message':
        'Answers come from the papers on your phone — no internet needed.',
    'ask.suggest_due': 'When is my electricity bill due?',
    'ask.suggest_week': "What's due this week?",
    'ask.suggest_total': 'Total spent on bills this year?',
    'ask.suggest_nid': 'My NID number',
    'ask.suggest_warranty': 'When does my warranty expire?',
    'ask.not_found': "I couldn't find the answer in your papers.",
    'ask.ai_button': 'Ask AI',
    'ask.ai_note':
        'Sends your question and the matching papers\' text, never images · @n free questions a month',
    'ask.ai_offline': 'Asking the AI needs the internet.',
    'ask.thinking': 'AI is looking…',
    'ask.badge_local': 'From your papers',
    'ask.badge_ai': 'AI answer — check it against the paper',
    'ask.consent_title': 'What is sent to the AI',
    'ask.consent_question': 'Your question.',
    'ask.consent_papers':
        'The name, date and text details of up to 8 papers that match it.',
    'ask.consent_masked':
        'NID, account, card and phone numbers are hidden — only the last 4 digits go.',
    'ask.consent_never': 'Never images, files or prescriptions.',
    'ask.consent_not_stored':
        "Kagoj's server doesn't keep your question or your papers' details.",
    'ask.consent_ok': 'Got it, send',
    'ask.err_offline': 'No internet — try again when connected.',
    'ask.err_quota': "This month's free AI questions are used up.",
    'ask.err_quota_until':
        "This month's free AI questions are used up — more from @date.",
    'ask.err_busy': 'The AI is busy — try again in a little while.',
    'ask.err_ai_off': 'The AI is switched off right now.',
    'ask.err_safety': "The AI couldn't answer this question.",
    'ask.err_failed': "Couldn't get an answer — try again.",
    'ask.a.due': '@paper — due @date (@status)',
    'ask.a.days_left': '@n days left',
    'ask.a.today': 'today',
    'ask.a.passed': 'passed',
    'ask.a.amount': '@paper — @amount',
    'ask.a.amount_dated': '@paper — @amount (@date)',
    'ask.a.total': '@period: @amount in total (@n paper(s))',
    'ask.a.total_all': '@amount in total (@n paper(s))',
    'ask.a.upcoming': '@n reminder(s) @period',
    'ask.a.upcoming_none': 'Nothing due @period.',
    'ask.a.upcoming_line': '@title — @date@status',
    'ask.a.number': '@paper — @label: @value',
    'ask.a.found': 'Found @n paper(s)',
    'ask.a.more': '@n more',
    'ask.period.today': 'today',
    'ask.period.thisWeek': 'in the next 7 days',
    'ask.period.thisMonth': 'this month',
    'ask.period.lastMonth': 'last month',
    'ask.period.thisYear': 'this year',
    'ask.period.lastYear': 'last year',
    'premium.title': 'Kagoj Premium',
    'premium.tagline':
        'Let AI read all your papers — no waiting for next month',
    'premium.benefit_reads': 'AI reads up to @n papers a month (free: @free)',
    'premium.benefit_asks': 'Up to @n AI questions a month (free: @free)',
    'premium.benefit_now': 'Papers waiting for AI are read right away',
    'premium.benefit_free_forever':
        'Saving, search and reminders stay free — your papers are never locked',
    'premium.monthly': 'Monthly',
    'premium.yearly': 'Yearly',
    'premium.per_month': ' /month',
    'premium.per_year': ' /year',
    'premium.save': 'Save @pct%',
    'premium.subscribe': 'Subscribe',
    'premium.verifying': 'Verifying…',
    'premium.restore': 'Restore purchases',
    'premium.legal':
        'Subscriptions renew automatically. Cancel any time in Google Play subscriptions; Premium stays until the end of the paid period.',
    'premium.unavailable':
        "Premium can't be bought right now. Please try again a little later.",
    'premium.ios_soon': 'Premium on iPhone is coming soon.',
    'premium.active_title': "You're on Premium",
    'premium.active_until': 'Until @date',
    'premium.renews': 'Renews automatically',
    'premium.not_renewing': "Won't renew — returns to free after this date",
    'premium.manage': 'Manage subscription',
    'premium.usage_title': 'This month',
    'premium.usage_reads': 'AI reads: @used / @limit',
    'premium.usage_asks': 'AI questions: @used / @limit',
    'premium.upgrade': 'Get Premium',
    'premium.banner':
        "@n paper(s) waiting for AI reading — this month's free limit is used",
    'premium.sheet_title': "This month's free AI reads are used",
    'premium.sheet_body':
        "Don't worry — the paper is saved and searchable. AI reads it on the 1st of next month, or right now with Premium.",
    'premium.sheet_later': 'Later',
    'premium.pending': 'Payment is pending — Premium starts once it completes.',
    'premium.welcome': 'Welcome to Premium! Waiting papers are being read now.',
    'premium.restore_none':
        'No active subscription found for this Google account.',
    'premium.err_store': "The purchase didn't go through — please try again.",
    'premium.err_invalid':
        "This purchase couldn't be verified. If you were charged, Google Play refunds it automatically.",
    'premium.err_verify_later':
        "Purchased, but it couldn't be verified right now. The app checks again when you're online.",
    'premium.err_not_active': 'This subscription has ended or is on hold.',
    // Settings (phase 12)
    'settings.title': 'Settings',
    'settings.appearance': 'Appearance',
    'settings.language': 'Language',
    'settings.theme': 'Theme',
    'settings.theme_system': 'Same as phone',
    'settings.theme_light': 'Light',
    'settings.theme_dark': 'Dark',
    'settings.security': 'Security',
    'settings.lock': 'App lock',
    'settings.lock_sub': 'Ask for a PIN or fingerprint to open',
    'settings.change_pin': 'Change PIN',
    'settings.biometric': 'Unlock with fingerprint / face',
    'settings.lock_after': 'Lock after',
    'settings.lock_now': 'Immediately',
    'settings.lock_seconds': '@n seconds',
    'settings.lock_minutes': '@n minute(s)',
    'settings.premium': 'Premium',
    'settings.premium_active': 'Kagoj Premium is on',
    'settings.premium_free': 'Free plan',
    'settings.premium_sub': 'More AI reads and questions',
    'settings.notifications': 'Notifications',
    'settings.notifications_reminders': 'Reminder notifications',
    'settings.notif_on': 'On',
    'settings.notif_off': "Off — reminders won't arrive. Tap to turn on",
    'settings.ai': 'AI',
    'settings.ask_consent': 'Allow sending to “Ask AI”',
    'settings.ask_consent_sub':
        "If off, you'll be asked again before the next AI question",
    'settings.data': 'Your data',
    'settings.export': 'Export data',
    'settings.export_sub': 'All papers and details in one ZIP file',
    'settings.export_body':
        'Creates one ZIP with every paper’s original photos/PDF, a spreadsheet (CSV) and all details (JSON). Then save or send it to Drive, Files or anywhere.',
    'settings.export_warning':
        'This file is not encrypted — anyone who gets it can see everything. Keep it somewhere safe.',
    'settings.export_go': 'Export',
    'settings.export_again': 'Share again',
    'settings.export_progress': '@done / @total papers…',
    'settings.export_done': '@papers paper(s), @files file(s) exported',
    'settings.export_failed': "Couldn't export. Please try again.",
    'settings.delete_all': 'Delete all data',
    'settings.delete_all_sub':
        'Every paper, reminder and setting on this phone',
    'settings.delete_title': 'Delete all data?',
    'settings.delete_body':
        "All papers, photos, details, reminders, app lock and settings are permanently removed from this phone. This can't be undone. Export first if you need a copy.",
    'settings.delete_kept':
        "Kept: this month's AI-read count and any Premium subscription (on our server, without your name) — no papers or details.",
    'settings.delete_type': 'Type DELETE to confirm',
    'settings.delete_go': 'Delete everything',
    'settings.delete_failed':
        'Not everything could be deleted. Close and reopen the app, then try again.',
    'settings.about': 'About',
    'settings.privacy': 'Privacy policy',
    'settings.licenses': 'Open-source licenses',
    'settings.version': 'Version',
    // App lock
    'lock.title': 'Enter PIN',
    'lock.wrong': 'Wrong PIN',
    'lock.wait': 'Too many tries. Try again in @s seconds.',
    'lock.use_biometric': 'Unlock with fingerprint',
    'lock.biometric_reason': 'Unlock Kagoj',
    'lock.backspace': 'Delete',
    'lock_setup.title': 'App lock',
    'lock_setup.current': 'Enter your current PIN',
    'lock_setup.create': 'Choose a new PIN',
    'lock_setup.confirm': 'Enter the PIN again',
    'lock_setup.hint': '4 to 6 digits',
    'lock_setup.mismatch': "The PINs didn't match — try again",
    'lock_setup.warning':
        "A forgotten PIN can't be recovered. You'd have to clear the app's data in phone settings, which deletes all papers too.",
    // Export file
    'export.col_title': 'Title',
    'export.col_type': 'Type',
    'export.col_issuer': 'Issuer',
    'export.col_date': 'Date',
    'export.col_amount': 'Amount',
    'export.col_currency': 'Currency',
    'export.col_favorite': 'Favourite',
    'export.col_fields': 'Details',
    'export.col_added': 'Added',
    'export.col_folder': 'Folder',
    'export.readme':
        'Export from the Kagoj app.\npapers.csv — spreadsheet (Excel / Google Sheets).\npapers.json — all details and reminders.\npapers/ — each paper’s original photos or PDF.\nThis file is not encrypted.',
    // Privacy policy
    'policy.intro':
        'Kagoj (Xpreso Lab) keeps your papers on your phone. This explains in plain words what goes where, and why. We never sell data and show no ads.',
    'policy.device.title': 'What stays on your phone',
    'policy.device.body':
        "Paper photos and PDFs, the details read from them and your reminders stay on your phone in an encrypted database (SQLCipher), with its key in the phone's secure storage. We don't receive them.",
    'policy.ai.title': 'AI reading',
    'policy.ai.body':
        "To read a paper with AI, a small copy of one page (about 1024 pixels) goes over an encrypted connection to our server (Cloudflare), which passes it to an AI service (Cloudflare Workers AI or Anthropic) and returns the result. We don't store the image; we keep only usage records (time, size, outcome — no image or text). The AI services we use don't train on this data. You can always fill in details yourself instead.",
    'policy.ask.title': '“Ask AI”',
    'policy.ask.body':
        'Answers found on your phone send nothing. Only when you tap “Ask AI” and agree, your question and a text summary of up to 8 related papers are sent. No images, never prescriptions, and ID-like numbers show only their last 4 digits. You can withdraw this in Settings.',
    'policy.services.title': 'What runs the app',
    'policy.services.body':
        "Google Firebase creates an anonymous ID (no name, email or phone number). Our server counts the month's AI reads/questions against it. If the app crashes, error details (phone model, Android version, app version) go to Firebase Crashlytics. Reminder notifications are created on the phone.",
    'policy.purchases.title': 'Buying Premium',
    'policy.purchases.body':
        'Google Play handles payment. To check a purchase is real we receive only its token, plan and dates — never card or payment details.',
    'policy.drive.title': 'Google Drive backup',
    'policy.drive.body':
        "Coming soon: only if you turn it on, an encrypted backup is kept in a private app folder in your own Google Drive. We can't see it.",
    'policy.security.title': 'Security',
    'policy.security.body':
        "With app lock (PIN / fingerprint) on, opening the app needs it and the app's preview is hidden in Recents. An exported ZIP is not encrypted, so keep it safe.",
    'policy.delete.title': 'Deleting data',
    'policy.delete.body':
        "Delete any paper at any time. Settings → Delete all data removes everything from the phone. To have the anonymous usage counts on our server removed, contact us at the address on Kagoj's Google Play page.",
    'policy.age.title': 'Age',
    'policy.age.body': 'Kagoj is for people aged 18 or over.',
    'policy.changes.title': 'Changes',
    'policy.changes.body':
        "If this policy changes, we'll say so in the app and on the Google Play page.",
    'policy.updated': 'Last updated: 23 December 2026',
    'policy.open_web': 'View on the web',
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
