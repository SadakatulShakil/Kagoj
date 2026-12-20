import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';

/// Connectivity state for the whole app.
///
/// - `isOffline` drives the offline banner and offline views.
/// - [onReconnect] fires on every offline → online transition; the AI queue
///   worker (phase 5) listens to it to resume pending jobs.
///
/// Note: "online" means a network interface is up, not that Google is
/// reachable. Callers still map real request failures to `NetworkException`.
class NetworkController extends GetxController {
  NetworkController({Connectivity? connectivity})
    : _connectivity = connectivity ?? Connectivity();

  final Connectivity _connectivity;
  StreamSubscription<List<ConnectivityResult>>? _sub;
  final _reconnect = StreamController<void>.broadcast();

  final RxBool _offline = false.obs;

  bool get isOffline => _offline.value;
  RxBool get offline => _offline;
  Stream<void> get onReconnect => _reconnect.stream;

  @override
  void onInit() {
    super.onInit();
    unawaited(_bootstrap());
  }

  Future<void> _bootstrap() async {
    try {
      _apply(await _connectivity.checkConnectivity());
      _sub = _connectivity.onConnectivityChanged.listen(_apply);
    } catch (e) {
      // Plugin missing (tests / unsupported platform): assume online.
      debugPrint('NetworkController: connectivity unavailable: $e');
    }
  }

  @visibleForTesting
  void applyForTest(List<ConnectivityResult> results) => _apply(results);

  void _apply(List<ConnectivityResult> results) {
    final nowOffline =
        results.isEmpty || results.every((r) => r == ConnectivityResult.none);
    final wasOffline = _offline.value;
    _offline.value = nowOffline;
    if (wasOffline && !nowOffline) _reconnect.add(null);
  }

  @override
  void onClose() {
    unawaited(_sub?.cancel());
    unawaited(_reconnect.close());
    super.onClose();
  }
}
