import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// Forms stay this wide at most, like onboarding, so fields and buttons
/// don't stretch across a big desktop window.
const double readableWidth = 480;

/// Padding for a full-width scrolling list whose content should be centered
/// and at most [readableWidth] wide. Unlike a narrow centered box, the list
/// keeps its scrollbar at the window edge and scrolls anywhere under the
/// mouse. On a phone this is just [side].
EdgeInsets readablePadding(
  BuildContext context, {
  double side = 24,
  double vertical = 24,
}) {
  final width = MediaQuery.sizeOf(context).width;
  final h = math.max(side, (width - readableWidth) / 2);
  return EdgeInsets.symmetric(horizontal: h, vertical: vertical);
}
