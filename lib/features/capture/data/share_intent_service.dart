import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:share_handler/share_handler.dart';

import '../../../core/error/error_reporter.dart';
import '../../../routes/app_routes.dart';
import '../models/capture_source.dart';

/// Thin seam over share_handler so tests can fake the platform side.
class ShareSource {
  const ShareSource();

  Future<List<String>> initial() async =>
      _paths(await ShareHandlerPlatform.instance.getInitialSharedMedia());

  Stream<List<String>> get stream =>
      ShareHandlerPlatform.instance.sharedMediaStream.map(_paths);

  Future<void> resetInitial() =>
      ShareHandlerPlatform.instance.resetInitialSharedMedia();

  static List<String> _paths(SharedMedia? media) => [
    for (final a in media?.attachments ?? const <SharedAttachment?>[])
      if (a != null && a.path.isNotEmpty) a.path,
  ];
}

/// Receives files shared to Kagoj from other apps (WhatsApp, gallery, files).
///
/// Shares can arrive before the app can show them — on a cold start the
/// splash is still running, and on a first run onboarding isn't done. They
/// are held until [markReady] (called by the vault once home is showing),
/// then the review screen opens with them. Android only for now; the iOS
/// Share Extension is deferred.
class ShareIntentService extends GetxService {
  ShareIntentService({
    ShareSource source = const ShareSource(),
    Future<void> Function(List<CaptureSource> sources)? deliver,
    bool? enabled,
  }) : _source = source,
       _deliver = deliver ?? _defaultDeliver,
       _enabled = enabled ?? (!kIsWeb && Platform.isAndroid);

  final ShareSource _source;
  final Future<void> Function(List<CaptureSource> sources) _deliver;
  final bool _enabled;

  StreamSubscription<List<String>>? _sub;
  List<String>? _pending;
  bool _ready = false;
  bool _delivering = false;
  bool _started = false;

  @visibleForTesting
  List<String>? get pending => _pending;

  Future<void> start() async {
    if (!_enabled || _started) return;
    _started = true;
    try {
      _sub = _source.stream.listen(_receive, onError: _onError);
      _receive(await _source.initial());
    } catch (e, s) {
      _onError(e, s);
    }
  }

  /// Home is showing: deliver anything waiting, and future shares directly.
  void markReady() {
    _ready = true;
    unawaited(_flush());
  }

  void _receive(List<String> paths) {
    if (paths.isEmpty) return;
    _pending = paths; // a newer share replaces an undelivered older one
    unawaited(_flush());
  }

  Future<void> _flush() async {
    final paths = _pending;
    if (!_ready || paths == null || _delivering) return;
    _delivering = true;
    _pending = null;
    try {
      final sources = await Future.wait(
        paths.map((p) => CaptureSource.fromFile(p, CaptureOrigin.share)),
      );
      // Clear the cold-start share so a later relaunch doesn't replay it.
      await _source.resetInitial();
      await _deliver(sources);
    } catch (e, s) {
      _onError(e, s);
    } finally {
      _delivering = false;
    }
    // Something arrived while we were delivering.
    if (_pending != null) await _flush();
  }

  void _onError(Object e, [StackTrace? s]) =>
      ErrorReporter.recordNonFatal(e, s, 'ShareIntentService');

  static Future<void> _defaultDeliver(List<CaptureSource> sources) =>
      Get.toNamed<void>(AppRoutes.capture, arguments: sources) ??
      Future.value();

  @override
  void onClose() {
    unawaited(_sub?.cancel());
    super.onClose();
  }
}
