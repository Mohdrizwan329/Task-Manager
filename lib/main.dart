import 'package:flutter/material.dart';

import 'app.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // Startup work happens inside [AppBootstrap] rather than here, so the splash
  // screen is on screen while it runs instead of a blank window.
  runApp(const AppBootstrap());
}
