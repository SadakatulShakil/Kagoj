import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

import '../../../../core/error/error_reporter.dart';
import '../../../../core/localization/app_translations.dart';
import '../../../../core/notifications/notification_gateway.dart';
import '../../../../core/services/user_pref_service.dart';
import '../../../../database/app_database.dart';
import '../../../../routes/app_routes.dart';
import '../../data/reminder_scheduler.dart';

/// Keeps reminder notifications in step with the database while the app
/// runs (UI isolate), and opens the paper when one is tapped.
///
/// Syncs (debounced) when reminders or papers change — whoever changed them
/// — on resume, and when the language changes. Taps that launched the app
/// wait for [markReady] (home on screen), like shared files do.
class ReminderNotificationService extends GetxService
    with WidgetsBindingObserver {
  ReminderNotificationService({
    required this.db,
    NotificationGateway? gateway,
    String Function()? language,
    Stream<String>? languageChanges,
    this.debounce = const Duration(milliseconds: 800),
    DateTime Function()? clock,
    void Function(String route)? navigate,
  }) : gateway = gateway ?? LocalNotificationGateway(),
       _language = language ?? (() => UserPrefService().appLanguage),
       _languageChanges = languageChanges,
       _navigate = navigate ?? ((r) => Get.toNamed<void>(r)) {
    scheduler = ReminderScheduler(
      db: db,
      gateway: this.gateway,
      language: _language,
      clock: clock,
    );
  }

  final AppDatabase db;
  final NotificationGateway gateway;
  final Duration debounce;
  final String Function() _language;
  final Stream<String>? _languageChanges;
  final void Function(String route) _navigate;
  late final ReminderScheduler scheduler;

  final _subs = <StreamSubscription<Object?>>[];
  Timer? _timer;
  Future<void>? _running;
  bool _again = false;
  bool _ready = false;
  String? _pendingRoute;

  @override
  void onInit() {
    super.onInit();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_start());
  }

  Future<void> _start() async {
    try {
      await _initGateway();
      _subs
        ..add(gateway.taps.listen(_onTap))
        ..add(
          db.remindersDao.watchActiveWithPapers().listen(
            (_) => requestSync(),
            onError: (Object e, StackTrace s) =>
                ErrorReporter.recordNonFatal(e, s, 'Reminders watch'),
          ),
        );
      final langs = _languageChanges;
      if (langs != null) {
        _subs.add(
          langs.listen((_) async {
            await _initGateway(); // Channel name in the new language.
            requestSync(immediately: true);
          }),
        );
      }
      final launch = await gateway.launchPayload();
      if (launch != null) _onTap(launch);
    } catch (e, s) {
      ErrorReporter.recordNonFatal(e, s, 'ReminderNotificationService.start');
    }
  }

  Future<void> _initGateway() {
    final lang = _language();
    return gateway.init(
      channelName: AppTranslations.text(lang, 'reminder.channel_name'),
      channelDescription: AppTranslations.text(lang, 'reminder.channel_desc'),
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Catches up on the background isolate's AI reminders and on time
    // passing (repeats, the 60-notification window).
    if (state == AppLifecycleState.resumed) requestSync();
  }

  /// Schedules a sync after [debounce] (bursts of writes → one sync).
  void requestSync({bool immediately = false}) {
    _timer?.cancel();
    _timer = Timer(immediately ? Duration.zero : debounce, () {
      unawaited(syncNow());
    });
  }

  /// Runs a sync now; calls during a sync queue exactly one more.
  Future<void> syncNow() async {
    if (_running != null) {
      _again = true;
      return _running;
    }
    final run = _syncLoop();
    _running = run;
    try {
      await run;
    } finally {
      _running = null;
    }
  }

  Future<void> _syncLoop() async {
    do {
      _again = false;
      try {
        await scheduler.sync();
      } catch (e, s) {
        ErrorReporter.recordNonFatal(e, s, 'Reminder sync');
      }
    } while (_again);
  }

  // ── Taps ────────────────────────────────────────────────────────────────

  void _onTap(String payload) {
    final p = ReminderPayload.decode(payload);
    final paperId = p?.paperId;
    final route = paperId == null
        ? AppRoutes.reminders
        : AppRoutes.paperFor(paperId);
    if (_ready) {
      _navigate(route);
    } else {
      _pendingRoute = route;
    }
  }

  /// Home is on screen: a tap that launched the app may navigate now.
  void markReady() {
    _ready = true;
    final route = _pendingRoute;
    _pendingRoute = null;
    if (route != null) _navigate(route);
  }

  @override
  void onClose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    for (final s in _subs) {
      unawaited(s.cancel());
    }
    super.onClose();
  }
}
