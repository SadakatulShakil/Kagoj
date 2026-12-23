import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../../../core/responsive/breakpoints.dart';
import '../../../../core/responsive/responsive_layout.dart';
import '../../../../core/theme/app_fonts.dart';
import '../../../../core/widgets/async_state_builder.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../../database/app_database.dart';
import '../../../capture/presentation/widgets/add_paper_sheet.dart';
import '../../domen/controllers/vault_controller.dart';
import '../../models/vault_filter.dart';
import '../widgets/paper_grid_card.dart';
import '../widgets/paper_list_tile.dart';
import '../widgets/type_filter_bar.dart';
import '../widgets/vault_search_field.dart';

/// Home: search, type chips, and the papers as a grid or a list.
class VaultPage extends StatelessWidget {
  const VaultPage({super.key});

  /// Grid cells are at most this wide (dp): 2 columns on a 360dp phone,
  /// 3 on a small tablet, 5+ on large tablets / unfolded foldables.
  static const double gridMaxCellWidth = 190;

  /// The grid may use more width than single-column content before capping.
  static const double gridMaxWidth = 1200;

  @override
  Widget build(BuildContext context) {
    final c = Get.find<VaultController>();
    return Scaffold(
      appBar: AppBar(
        title: Text('vault.title'.tr),
        actions: [
          Obx(() {
            final grid = c.layout.value == VaultLayout.grid;
            return IconButton(
              key: const Key('vault_layout_toggle'),
              tooltip: (grid ? 'vault.layout_list' : 'vault.layout_grid').tr,
              onPressed: c.toggleLayout,
              icon: Icon(
                grid ? Icons.view_agenda_outlined : Icons.grid_view_rounded,
              ),
            );
          }),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('vault_add'),
        onPressed: () => AddPaperSheet.show(context),
        icon: const Icon(Icons.add_rounded),
        label: Text(
          'capture.add'.tr,
          style: AppFonts.style(fontSize: 15.sp, fontWeight: FontWeight.w600),
        ),
      ),
      body: Obx(() {
        final grid = c.layout.value == VaultLayout.grid;
        final filtering = c.isFiltering;
        // A brand-new vault shows only the welcome view, no search/chips.
        final showTools = c.counts.isNotEmpty || filtering;
        return MaxWidthBox(
          maxWidth: grid ? gridMaxWidth : Breakpoints.maxContentWidth,
          child: Column(
            children: [
              if (showTools) ...[
                Padding(
                  padding: EdgeInsets.fromLTRB(12.w, 8.h, 12.w, 4.h),
                  child: VaultSearchField(controller: c),
                ),
                TypeFilterBar(controller: c),
              ],
              Expanded(
                child: AsyncStateBuilder<List<Paper>>(
                  state: c.state.value,
                  onRetry: c.retry,
                  empty: filtering
                      ? EmptyView(
                          key: const Key('vault_no_results'),
                          icon: Icons.search_off_rounded,
                          titleKey: 'vault.no_results_title',
                          messageKey: 'vault.no_results_message',
                          action: OutlinedButton.icon(
                            key: const Key('vault_clear_filters'),
                            onPressed: c.clearAll,
                            icon: const Icon(Icons.filter_alt_off_rounded),
                            label: Text('vault.clear_filters'.tr),
                          ),
                        )
                      : const EmptyView(
                          key: Key('vault_empty'),
                          icon: Icons.folder_open_rounded,
                          titleKey: 'vault.empty_title',
                          messageKey: 'vault.empty_message',
                        ),
                  builder: (context, papers) => grid
                      ? _PaperGrid(papers: papers, controller: c)
                      : _PaperList(papers: papers, controller: c),
                ),
              ),
            ],
          ),
        );
      }),
    );
  }
}

/// Bottom room so the FAB never covers the last row.
EdgeInsets _listPadding() => EdgeInsets.fromLTRB(12.w, 8.h, 12.w, 96.h);

class _PaperGrid extends StatelessWidget {
  const _PaperGrid({required this.papers, required this.controller});

  final List<Paper> papers;
  final VaultController controller;

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      key: const Key('vault_grid'),
      padding: _listPadding(),
      gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: VaultPage.gridMaxCellWidth,
        mainAxisSpacing: 10.r,
        crossAxisSpacing: 10.r,
        childAspectRatio: PaperGridCard.aspectRatio,
      ),
      itemCount: papers.length,
      itemBuilder: (_, i) {
        final p = papers[i];
        return PaperGridCard(
          paper: p,
          onTap: () => controller.open(p),
          onToggleFavorite: () => controller.toggleFavorite(p),
        );
      },
    );
  }
}

class _PaperList extends StatelessWidget {
  const _PaperList({required this.papers, required this.controller});

  final List<Paper> papers;
  final VaultController controller;

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      key: const Key('vault_list'),
      padding: _listPadding(),
      itemCount: papers.length,
      separatorBuilder: (_, _) => SizedBox(height: 8.h),
      itemBuilder: (_, i) {
        final p = papers[i];
        return PaperListTile(
          paper: p,
          onTap: () => controller.open(p),
          onToggleFavorite: () => controller.toggleFavorite(p),
        );
      },
    );
  }
}
