import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';

const phone = Size(412, 915);
const tablet = Size(1280, 800);
const uprightTablet = Size(800, 1280);

extension WindowSize on WidgetTester {
  /// Gives the window a size, until the test ends.
  void setWindow(Size size) {
    view.devicePixelRatio = 1;
    view.physicalSize = size;
    addTearDown(view.reset);
  }
}
