import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';

void main() {
  // No automatic retries: they would repeat failed logins and spend the daily quota.
  runApp(ProviderScope(retry: (_, _) => null, child: const SolarMonitorApp()));
}
