import 'package:flutter/widgets.dart';

/// Material 3 window size classes, by logical width (dp).
enum WindowSize { compact, medium, expanded }

class Breakpoints {
  Breakpoints._();

  /// Phones in portrait (incl. 360dp small phones).
  static const double medium = 600;

  /// Large tablets, unfolded foldables, landscape tablets → two-pane.
  static const double expanded = 840;

  /// Content never grows wider than this on big screens (single-pane).
  static const double maxContentWidth = 720;

  /// Fixed width of the list pane in two-pane layouts.
  static const double listPaneWidth = 380;

  static WindowSize of(double width) {
    if (width >= expanded) return WindowSize.expanded;
    if (width >= medium) return WindowSize.medium;
    return WindowSize.compact;
  }

  static WindowSize ofContext(BuildContext context) =>
      of(MediaQuery.sizeOf(context).width);
}
