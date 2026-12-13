// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/providers/repository_providers.dart';
import 'core/providers/settings_providers.dart';
import 'core/settings/app_settings.dart';
import 'core/storage/repositories.dart';
import 'core/theme/app_theme.dart';
import 'core/ui/glass/glass_recede.dart';
import 'features/shell/app_shell_page.dart';

class FitnessRecordApp extends ConsumerWidget {
  const FitnessRecordApp({super.key, this.home});

  final Widget? home;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings =
        ref.watch(appSettingsProvider).valueOrNull ?? AppSettings.defaults;
    final resolvedMode = AppTheme.resolveThemeMode(settings.themeMode);

    return MaterialApp(
      title: 'IronLog',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: resolvedMode,
      builder: (context, child) => GlassRecede(
        child: child ?? const SizedBox.shrink(),
      ),
      home: home ?? const AppShellPage(),
    );
  }
}

Widget buildApp({FitnessRepositories? repositories, Widget? home}) =>
    ProviderScope(
      overrides: repositories == null
          ? const []
          : [fitnessRepositoriesProvider.overrideWithValue(repositories)],
      child: FitnessRecordApp(home: home),
    );
