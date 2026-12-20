import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kagoj/core/error/app_exception.dart';
import 'package:kagoj/core/services/update_service.dart';
import 'package:kagoj/features/splash/domen/controllers/splash_controller.dart';
import 'package:kagoj/routes/app_routes.dart';

void main() {
  late List<String> routes;
  late List<UpdateResult> handledUpdates;

  setUp(() {
    routes = [];
    handledUpdates = [];
  });

  SplashController build({
    Future<UpdateResult> Function()? checkUpdate,
    Future<void> Function()? openDatabase,
    bool onboarded = false,
  }) => SplashController(
    checkUpdate: checkUpdate ?? () async => UpdateResult.none(),
    openDatabase: openDatabase ?? () async {},
    hasOnboarded: () => onboarded,
    handleUpdate: (r) async => handledUpdates.add(r),
    navigate: routes.add,
    updateTimeout: const Duration(milliseconds: 50),
    dbTimeout: const Duration(milliseconds: 200),
    spinnerDelay: const Duration(milliseconds: 10),
  );

  test('decideRoute', () {
    expect(
      SplashController.decideRoute(hasOnboarded: false),
      AppRoutes.onboarding,
    );
    expect(SplashController.decideRoute(hasOnboarded: true), AppRoutes.home);
  });

  test('first launch → onboarding', () async {
    await build().run();
    expect(routes, [AppRoutes.onboarding]);
  });

  test('returning user → home', () async {
    await build(onboarded: true).run();
    expect(routes, [AppRoutes.home]);
  });

  test(
    'required update blocks routing and hands off to the update flow',
    () async {
      final c = build(
        checkUpdate: () async => UpdateResult.required(storeVersion: '2.0.0'),
      );
      await c.run();
      expect(routes, isEmpty);
      expect(handledUpdates.single.storeVersion, '2.0.0');
      expect(c.status.value, SplashStatus.updateRequired);
    },
  );

  test('update check failure or hang never blocks the user', () async {
    await build(checkUpdate: () async => throw StateError('play down')).run();
    await build(checkUpdate: () => Completer<UpdateResult>().future).run();
    expect(routes, [AppRoutes.onboarding, AppRoutes.onboarding]);
    expect(handledUpdates, isEmpty);
  });

  test('update check and DB open run concurrently', () async {
    final started = <String>[];
    final updateGate = Completer<UpdateResult>();
    final dbGate = Completer<void>();
    final c = build(
      checkUpdate: () {
        started.add('update');
        return updateGate.future;
      },
      openDatabase: () {
        started.add('db');
        return dbGate.future;
      },
    );
    final run = c.run();
    await Future<void>.delayed(Duration.zero);
    // Both are in flight before either has finished.
    expect(started, unorderedEquals(['update', 'db']));
    updateGate.complete(UpdateResult.none());
    dbGate.complete();
    await run;
    expect(routes, [AppRoutes.onboarding]);
  });

  test('DB failure shows the error state; retry recovers', () async {
    var fail = true;
    final c = build(
      openDatabase: () async {
        if (fail) throw StateError('file is not a database');
      },
    );

    await c.run();
    expect(c.status.value, SplashStatus.dbError);
    expect(c.error.value, isA<DatabaseException>());
    expect(routes, isEmpty);

    fail = false;
    await c.retry();
    expect(c.status.value, SplashStatus.working);
    expect(c.error.value, isNull);
    expect(routes, [AppRoutes.onboarding]);
  });

  test('DB open that hangs times out into the error state', () async {
    final c = build(openDatabase: () => Completer<void>().future);
    await c.run();
    expect(c.status.value, SplashStatus.dbError);
    expect(routes, isEmpty);
  });

  test('spinner only appears after the delay', () async {
    final gate = Completer<void>();
    final c = build(openDatabase: () => gate.future);
    final run = c.run();
    expect(c.showSpinner.value, isFalse);
    await Future<void>.delayed(const Duration(milliseconds: 30));
    expect(c.showSpinner.value, isTrue);
    gate.complete();
    await run;
  });
}
