import 'package:flutter/material.dart';

import 'state_views.dart';
import 'view_state.dart';

/// Renders a [ViewState] with the shared loading / empty / error / offline
/// widgets, so every screen gets all four states for free.
class AsyncStateBuilder<T> extends StatelessWidget {
  const AsyncStateBuilder({
    super.key,
    required this.state,
    required this.builder,
    this.onRetry,
    this.empty,
    this.loading,
  });

  final ViewState<T> state;
  final Widget Function(BuildContext context, T value) builder;
  final VoidCallback? onRetry;

  /// Screen-specific empty view (defaults to [EmptyView]).
  final Widget? empty;

  /// Screen-specific loading view, e.g. a skeleton (defaults to [LoadingView]).
  final Widget? loading;

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 200),
      child: KeyedSubtree(
        key: ValueKey(state.runtimeType),
        child: switch (state) {
          LoadingState() => loading ?? const LoadingView(),
          EmptyState() => empty ?? const EmptyView(),
          OfflineState() => OfflineView(onRetry: onRetry),
          ErrorState(:final error) => ErrorView(error: error, onRetry: onRetry),
          DataState(:final value) => builder(context, value),
        },
      ),
    );
  }
}
