import 'dart:math';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../../core/error/app_exception.dart';
import '../../../../database/db_service.dart';
import '../../data/capture_repository.dart';
import '../../data/pickers.dart';
import '../../models/capture_source.dart';

/// Review screen state: the pages being assembled into one paper, and save.
class CaptureController extends GetxController {
  CaptureController({
    CaptureRepository? repository,
    CapturePickers? pickers,
    List<CaptureSource>? initialSources,
    void Function(String paperId)? onSaved,
    void Function(AppException error)? notify,
    Future<bool> Function()? confirmDiscard,
  }) : _repository = repository,
       _initial = initialSources,
       _onSaved = onSaved ?? _defaultOnSaved,
       _notify = notify ?? _defaultNotify,
       _confirmDiscard = confirmDiscard ?? _defaultConfirmDiscard {
    _pickers =
        pickers ??
        CapturePickers(
          onScannerFallback: () =>
              _notify(const ValidationException('capture.scanner_unavailable')),
        );
  }

  CaptureRepository? _repository;
  late final CapturePickers _pickers;
  final List<CaptureSource>? _initial;
  final void Function(String paperId) _onSaved;
  final void Function(AppException error) _notify;
  final Future<bool> Function() _confirmDiscard;

  final pages = <CaptureSource>[].obs;
  final saving = false.obs;
  final picking = false.obs;
  bool _saved = false;

  CaptureRepository get repository =>
      _repository ??= CaptureRepository(db: DbService.database);

  bool get isPdf => pages.isNotEmpty && pages.first.isPdf;
  int get remaining => max(0, CaptureLimits.maxPages - pages.length);
  bool get canAddMore => !isPdf && remaining > 0 && !saving.value;
  bool get hasUnsaved => pages.isNotEmpty && !_saved;

  @override
  void onInit() {
    super.onInit();
    addSources(_initial ?? _routeSources());
  }

  static List<CaptureSource> _routeSources() {
    final args = Get.arguments;
    return args is List<CaptureSource> ? args : const [];
  }

  /// Adds picked files if they can join this paper; otherwise explains why.
  /// Too many images: keeps as many as fit and says so.
  void addSources(List<CaptureSource> incoming) {
    if (incoming.isEmpty) return;
    try {
      CaptureRepository.validate([...pages, ...incoming]);
      pages.addAll(incoming);
    } on ValidationException catch (e) {
      final allImages = incoming.every((s) => s.isImage) && !isPdf;
      if (e.key == 'capture.too_many_pages' && allImages) {
        pages.addAll(incoming.take(remaining));
      }
      _notify(e);
    }
  }

  Future<void> addFromCamera() =>
      _pick(() => _pickers.scan(maxPages: remaining));

  Future<void> addFromGallery() =>
      _pick(() => _pickers.gallery(maxPages: remaining));

  Future<void> _pick(Future<List<CaptureSource>> Function() picker) async {
    if (picking.value || !canAddMore) return;
    picking.value = true;
    try {
      addSources(await picker());
    } catch (e, s) {
      _notify(AppException.from(e, s));
    } finally {
      picking.value = false;
    }
  }

  void removeAt(int index) {
    if (saving.value || index < 0 || index >= pages.length) return;
    pages.removeAt(index);
  }

  Future<void> save() async {
    if (saving.value || pages.isEmpty) return;
    saving.value = true;
    final result = await repository.savePaper(pages.toList());
    result.when(
      success: (id) {
        _saved = true;
        _onSaved(id);
      },
      failure: (e) {
        saving.value = false;
        _notify(e);
      },
    );
  }

  /// Back/close: asks before throwing away unsaved pages.
  Future<bool> mayLeave() async {
    if (_saved || pages.isEmpty) return true;
    if (saving.value) return false; // don't abandon a save half-way
    return _confirmDiscard();
  }

  // ── Defaults (UI) ─────────────────────────────────────────────────────────

  static void _defaultOnSaved(String _) {
    Get.back<void>();
    Get.rawSnackbar(message: 'capture.saved'.tr);
  }

  static void _defaultNotify(AppException e) {
    Get.rawSnackbar(message: e.messageKey.trParams(e.messageParams));
  }

  static Future<bool> _defaultConfirmDiscard() async {
    final result = await Get.dialog<bool>(
      AlertDialog(
        title: Text('capture.discard_title'.tr),
        content: Text('capture.discard_message'.tr),
        actions: [
          TextButton(
            onPressed: () => Get.back(result: false),
            child: Text('capture.keep_editing'.tr),
          ),
          TextButton(
            onPressed: () => Get.back(result: true),
            child: Text('capture.discard'.tr),
          ),
        ],
      ),
    );
    return result ?? false;
  }
}
