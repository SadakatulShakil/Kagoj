import 'package:flutter/material.dart';

import 'breakpoints.dart';

/// Picks a builder by window size. [medium] falls back to [compact],
/// [expanded] falls back to [medium] then [compact].
///
/// Uses the parent's constraints (not the screen) so it also works inside a
/// pane of a two-pane layout.
class ResponsiveLayout extends StatelessWidget {
  const ResponsiveLayout({
    super.key,
    required this.compact,
    this.medium,
    this.expanded,
  });

  final WidgetBuilder compact;
  final WidgetBuilder? medium;
  final WidgetBuilder? expanded;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.hasBoundedWidth
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;
        return switch (Breakpoints.of(width)) {
          WindowSize.expanded => (expanded ?? medium ?? compact)(context),
          WindowSize.medium => (medium ?? compact)(context),
          WindowSize.compact => compact(context),
        };
      },
    );
  }
}

/// Centers [child] and caps its width at [maxWidth] — keeps phone layouts
/// readable on tablets instead of stretching edge to edge.
class MaxWidthBox extends StatelessWidget {
  const MaxWidthBox({
    super.key,
    required this.child,
    this.maxWidth = Breakpoints.maxContentWidth,
  });

  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: child,
      ),
    );
  }
}

/// List/detail layout: on expanded widths shows [primary] and [secondary]
/// side by side; otherwise only [primary] (the caller navigates to the detail
/// as a separate route).
///
/// [secondary] may be null when nothing is selected — [placeholder] is shown.
class TwoPane extends StatelessWidget {
  const TwoPane({
    super.key,
    required this.primary,
    this.secondary,
    this.placeholder,
    this.primaryWidth = Breakpoints.listPaneWidth,
  });

  final Widget primary;
  final Widget? secondary;
  final Widget? placeholder;
  final double primaryWidth;

  /// Whether the current context is wide enough to show both panes.
  static bool isTwoPane(BuildContext context) =>
      Breakpoints.ofContext(context) == WindowSize.expanded;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (Breakpoints.of(constraints.maxWidth) != WindowSize.expanded) {
          return primary;
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(width: primaryWidth, child: primary),
            VerticalDivider(width: 1, color: Theme.of(context).dividerColor),
            Expanded(
              child: secondary ?? placeholder ?? const SizedBox.shrink(),
            ),
          ],
        );
      },
    );
  }
}
