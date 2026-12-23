import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../../../core/responsive/breakpoints.dart';
import '../../../../core/responsive/responsive_layout.dart';
import '../../../../core/widgets/async_state_builder.dart';
import '../../../../core/widgets/confirm_dialog.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../../routes/app_routes.dart';
import '../../../vault/presentation/widgets/favorite_button.dart';
import '../../../vault/presentation/widgets/paper_display.dart';
import '../../domen/controllers/paper_detail_controller.dart';
import '../../models/paper_detail.dart';
import '../../models/reminder_draft.dart';
import '../pages/page_viewer_page.dart';
import 'paper_edit_form.dart';
import 'paper_info_section.dart';
import 'paper_pages_sliver.dart';
import 'reminders_section.dart';

/// The whole paper screen for [paperId]: as a route ([PaperDetailPage]) or
/// [embedded] in the vault's right pane on wide screens.
///
/// Uses the `PaperDetailController` tagged [paperId], creating (and later
/// deleting) it when none is registered — tests register their own.
class PaperDetailView extends StatefulWidget {
  const PaperDetailView({
    super.key,
    required this.paperId,
    this.embedded = false,
    this.startEditing = false,
    required this.onDeleted,
  });

  final String paperId;
  final bool embedded;
  final bool startEditing;

  /// After the paper was deleted (close the route / clear the selection).
  final VoidCallback onDeleted;

  @override
  State<PaperDetailView> createState() => _PaperDetailViewState();
}

class _PaperDetailViewState extends State<PaperDetailView> {
  late final PaperDetailController c;
  bool _owns = false;

  @override
  void initState() {
    super.initState();
    final tag = widget.paperId;
    if (Get.isRegistered<PaperDetailController>(tag: tag)) {
      c = Get.find<PaperDetailController>(tag: tag);
    } else {
      _owns = true;
      c = Get.put(
        PaperDetailController(paperId: tag, startEditing: widget.startEditing),
        tag: tag,
      );
    }
  }

  @override
  void dispose() {
    if (_owns) Get.delete<PaperDetailController>(tag: widget.paperId);
    super.dispose();
  }

  /// Back while editing: leave the form (asking first if anything changed).
  Future<void> _leaveEdit() async {
    final e = c.editor.value;
    if (e == null) return;
    if (e.isDirty) {
      final discard = await showConfirmDialog(
        context,
        titleKey: 'paper.edit.discard_title',
        messageKey: 'paper.edit.discard_message',
        confirmKey: 'paper.edit.discard',
        destructive: true,
      );
      if (!discard) return;
    }
    c.cancelEdit();
  }

  Future<void> _save() async {
    if (await c.saveEdit()) {
      Get.snackbar(
        'paper.edit.saved'.tr,
        '',
        snackPosition: SnackPosition.BOTTOM,
        duration: const Duration(seconds: 2),
      );
    }
  }

  Future<void> _delete() async {
    final ok = await showConfirmDialog(
      context,
      titleKey: 'paper.delete_title',
      messageKey: 'paper.delete_message',
      confirmKey: 'common.delete',
      destructive: true,
    );
    if (!ok) return;
    if (await c.deletePaper()) {
      widget.onDeleted();
      Get.snackbar(
        'paper.deleted'.tr,
        '',
        snackPosition: SnackPosition.BOTTOM,
        duration: const Duration(seconds: 2),
      );
    }
  }

  void _openViewer(PaperDetail d, int page) => Get.toNamed<void>(
    AppRoutes.pageViewerFor(d.paper.id),
    arguments: PageViewerArgs(paper: d.paper, initialPage: page),
  );

  void _remindMe(String title, DateTime date) => RemindersSection.openSheet(
    context,
    c,
    ReminderDraft.forDate(title: title, date: date),
  );

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final state = c.state.value;
      final paper = state.valueOrNull?.paper;
      final editor = c.editor.value;
      final editing = editor != null;
      return PopScope(
        canPop: !editing,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _leaveEdit();
        },
        child: Scaffold(
          appBar: AppBar(
            automaticallyImplyLeading: !widget.embedded || editing,
            leading: editing
                ? IconButton(
                    key: const Key('edit_cancel'),
                    tooltip: 'common.cancel'.tr,
                    icon: const Icon(Icons.close_rounded),
                    onPressed: _leaveEdit,
                  )
                : null,
            title: Text(
              editing ? 'paper.edit.heading'.tr : (paper?.displayTitle ?? ''),
            ),
            actions: [
              if (paper != null && !editing) ...[
                FavoriteButton(
                  key: const Key('paper_favorite'),
                  isFavorite: paper.isFavorite,
                  onPressed: c.toggleFavorite,
                ),
                IconButton(
                  key: const Key('paper_edit'),
                  tooltip: 'common.edit'.tr,
                  icon: const Icon(Icons.edit_outlined),
                  onPressed: c.startEdit,
                ),
                PopupMenuButton<String>(
                  key: const Key('paper_menu'),
                  onSelected: (v) {
                    if (v == 'delete') _delete();
                  },
                  itemBuilder: (_) => [
                    PopupMenuItem(
                      key: const Key('paper_delete'),
                      value: 'delete',
                      child: Text('paper.delete'.tr),
                    ),
                  ],
                ),
              ],
            ],
          ),
          bottomNavigationBar: editing
              ? _SaveBar(
                  saving: editor.saving.value,
                  onCancel: _leaveEdit,
                  onSave: _save,
                )
              : null,
          body: AsyncStateBuilder<PaperDetail>(
            state: state,
            onRetry: c.load,
            empty: const EmptyView(
              key: Key('paper_not_found'),
              icon: Icons.description_outlined,
              titleKey: 'paper.not_found',
              messageKey: null,
            ),
            builder: (context, detail) {
              final facts = editing
                  ? PaperEditForm(key: ObjectKey(editor), editor: editor)
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        PaperInfoSection(
                          detail: detail,
                          onRemindMe: _remindMe,
                          onFillManually: c.startEdit,
                        ),
                        SizedBox(height: 16.h),
                        RemindersSection(
                          reminders: detail.reminders,
                          controller: c,
                        ),
                      ],
                    );
              final pages = PaperPagesSliver(
                paper: detail.paper,
                onOpen: (p) => _openViewer(detail, p),
              );
              return ResponsiveLayout(
                compact: (_) => _SingleColumn(facts: facts, pages: pages),
                expanded: (_) => _SideBySide(facts: facts, pages: pages),
              );
            },
          ),
        ),
      );
    });
  }
}

EdgeInsets _pad() => EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 32.h);

class _SingleColumn extends StatelessWidget {
  const _SingleColumn({required this.facts, required this.pages});

  final Widget facts;
  final Widget pages;

  @override
  Widget build(BuildContext context) {
    return MaxWidthBox(
      child: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: _pad().copyWith(bottom: 0),
            sliver: SliverToBoxAdapter(child: facts),
          ),
          SliverPadding(padding: _pad(), sliver: pages),
        ],
      ),
    );
  }
}

/// Wide screens: pages on the left, facts on the right, scrolling apart.
class _SideBySide extends StatelessWidget {
  const _SideBySide({required this.facts, required this.pages});

  final Widget facts;
  final Widget pages;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: CustomScrollView(
            slivers: [SliverPadding(padding: _pad(), sliver: pages)],
          ),
        ),
        SizedBox(
          width: Breakpoints.listPaneWidth + 40,
          child: SingleChildScrollView(padding: _pad(), child: facts),
        ),
      ],
    );
  }
}

class _SaveBar extends StatelessWidget {
  const _SaveBar({
    required this.saving,
    required this.onCancel,
    required this.onSave,
  });

  final bool saving;
  final VoidCallback onCancel;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(16.w, 8.h, 16.w, 8.h),
        child: Row(
          children: [
            Expanded(
              child: OutlinedButton(
                key: const Key('edit_cancel_bottom'),
                onPressed: saving ? null : onCancel,
                child: Text('common.cancel'.tr),
              ),
            ),
            SizedBox(width: 12.w),
            Expanded(
              child: FilledButton.icon(
                key: const Key('edit_save'),
                onPressed: saving ? null : onSave,
                icon: saving
                    ? SizedBox.square(
                        dimension: 18.r,
                        child: const CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.check_rounded),
                label: Text('common.save'.tr),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
