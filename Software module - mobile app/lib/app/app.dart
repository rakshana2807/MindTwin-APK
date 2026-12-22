import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/constants/app_strings.dart';
import '../features/child_dashboard/domain/child_dashboard_providers.dart';
import '../features/child_dashboard/presentation/theme/child_clay_theme.dart';
import '../providers/app_providers.dart';
import 'router.dart';
import 'theme.dart';

class MindTwinApp extends ConsumerWidget {
  const MindTwinApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);
    final router = ref.watch(routerProvider);
    final isChild = ref.watch(isChildDashboardActiveProvider);

    return MaterialApp.router(
      title: AppStrings.appName,
      debugShowCheckedModeBanner: false,
      theme: isChild ? ChildTheme.themeData : AppTheme.lightTheme,
      darkTheme: isChild ? ChildTheme.themeData : AppTheme.darkTheme,
      themeMode: isChild ? ThemeMode.dark : themeMode,
      routerConfig: router,
    );
  }
}

