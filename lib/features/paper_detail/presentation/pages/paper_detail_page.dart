import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../../../core/responsive/breakpoints.dart';
import '../../../../core/responsive/responsive_layout.dart';
import '../../../../core/widgets/async_state_builder.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../vault/presentation/widgets/favorite_button.dart';
import '../../../vault/presentation/widgets/paper_display.dart';
import '../../domen/controllers/paper_detail_controller.dart';
import '../../models/paper_detail.dart';
import '../widgets/paper_info_section.dart';
import '../widgets/paper_pages_sliver.dart';

/// One paper: its pages and what is known about it. Read-only in phase 6;
/// phase 7 adds zoom, editing and reminders on this same screen.
class PaperDetailPage extends StatelessWidget {
  const PaperDetailPage({super.key});

  @override
  Widget build(BuildContext context) {
    final c = Get.find<PaperDetailController>();
    return Obx(() {
      final state = c.state.value;
      final paper = state.valueOrNull?.paper;
      return Scaffold(
        appBar: AppBar(
          title: Text(paper?.displayTitle ?? ''),
          actions: [
            if (paper != null)
              FavoriteButton(
                key: const Key('paper_favorite'),
                isFavorite: paper.isFavorite,
                onPressed: c.toggleFavorite,
              ),
          ],
        ),
        body: AsyncStateBuilder<PaperDetail>(
          state: state,
          onRetry: c.load,
          empty: const EmptyView(
            key: Key('paper_not_found'),
            icon: Icons.description_outlined,
            titleKey: 'paper.not_found',
            messageKey: null,
          ),
          builder: (context, detail) => ResponsiveLayout(
            compact: (_) => _SingleColumn(detail: detail),
            expanded: (_) => _SideBySide(detail: detail),
          ),
        ),
      );
    });
  }
}

EdgeInsets _pad() => EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 32.h);

class _SingleColumn extends StatelessWidget {
  const _SingleColumn({required this.detail});

  final PaperDetail detail;

  @override
  Widget build(BuildContext context) {
    return MaxWidthBox(
      child: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: _pad().copyWith(bottom: 0),
            sliver: SliverToBoxAdapter(child: PaperInfoSection(detail: detail)),
          ),
          SliverPadding(
            padding: _pad(),
            sliver: PaperPagesSliver(paper: detail.paper),
          ),
        ],
      ),
    );
  }
}

/// Wide screens: pages on the left, facts on the right, scrolling apart.
class _SideBySide extends StatelessWidget {
  const _SideBySide({required this.detail});

  final PaperDetail detail;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: CustomScrollView(
            slivers: [
              SliverPadding(
                padding: _pad(),
                sliver: PaperPagesSliver(paper: detail.paper),
              ),
            ],
          ),
        ),
        SizedBox(
          width: Breakpoints.listPaneWidth + 40,
          child: SingleChildScrollView(
            padding: _pad(),
            child: PaperInfoSection(detail: detail),
          ),
        ),
      ],
    );
  }
}
