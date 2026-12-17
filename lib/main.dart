import 'package:material_ui/material_ui.dart';

import 'core/theme/app_theme.dart';
import 'screens/main_navigation_screen.dart';

void main() {
  runApp(const LastPawnApp());
}

class LastPawnApp extends StatelessWidget {
  const LastPawnApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Last Pawn',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.darkTheme,
      home: const MainNavigationScreen(),
    );
  }
}
