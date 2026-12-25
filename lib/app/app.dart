import 'dart:async';

import 'package:flutter/foundation.dart' show debugPrint, defaultTargetPlatform;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:field_notes/data/sync/background/sync_availability.dart';
import 'package:field_notes/design/tokens/field_notes_colors.dart';
import 'package:field_notes/domain/platform/desktop_platform.dart';
import 'package:field_notes/domain/settings/settings.dart';
import 'package:field_notes/features/capture/core/capture.dart';
import 'package:field_notes/features/onboarding/onboarding.dart';
import 'package:field_notes/features/opening/opening_cover.dart';
import 'package:field_notes/features/opening/opening_providers.dart';
import 'package:field_notes/features/sound/output_route.dart';
import 'package:field_notes/features/updates/ui/update_restart_splash.dart';
import 'package:field_notes/state/settings_providers.dart';
import 'package:field_notes/state/sync_providers.dart';

import 'capture/app_capture_routes.dart';
import 'macos_menu_bar.dart';
import 'macos_text_shortcuts.dart';
import 'shell/app_shell.dart';
import 'shell/system_bars.dart';
import 'shell/window_chrome.dart';
import 'shell/windows_caption_buttons.dart';
import 'theme/app_theme.dart';

const Duration _settingsWait = Duration(seconds: 1);

Future<FieldNotesApp> fieldNotesAppForThisDevice() async {
  final bool syncAvailable = await syncAvailableOnThisDevice(
    platform: defaultTargetPlatform,
  );
  return FieldNotesApp(
    syncAvailable: syncAvailable,
    playsOpening: true,
    sweepsResetLeftovers: true,
  );
}

class FieldNotesApp extends StatelessWidget {
  const FieldNotesApp({
    super.key,
    this.syncAvailable = true,
    this.playsOpening = false,
    this.sweepsResetLeftovers = false,
  });

  final bool syncAvailable;
  final bool playsOpening;
  final bool sweepsResetLeftovers;

  @override
  Widget build(BuildContext context) {
    return ProviderScope(
      retry: (retryCount, error) => null,
      overrides: [
        captureRoutesProvider.overrideWithValue(appCaptureRoutes),
        syncAvailableProvider.overrideWithValue(syncAvailable),
        playsOpeningProvider.overrideWithValue(playsOpening),
      ],
      child: _ThemedApp(sweepsResetLeftovers: sweepsResetLeftovers),
    );
  }

  static Widget _appBuilder(BuildContext context, Widget? child) {
    final Widget scaled = AppTextScale(
      child: UpdateRestartCover(child: OpeningCover(child: child!)),
    );
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: systemBarsOver(Theme.of(context).brightness),
      child: switch (defaultTargetPlatform) {
        TargetPlatform.macOS => MacosMenuBar(
          child: MacosTextShortcuts(child: scaled),
        ),
        TargetPlatform.windows => WindowsWindowFrame(child: scaled),
        _ => scaled,
      },
    );
  }
}

class _ThemedApp extends ConsumerStatefulWidget {
  const _ThemedApp({required this.sweepsResetLeftovers});

  final bool sweepsResetLeftovers;

  @override
  ConsumerState<_ThemedApp> createState() => _ThemedAppState();
}

class _ThemedAppState extends ConsumerState<_ThemedApp> {
  Timer? _settingsTimeout;
  bool _settingsReady = false;

  @override
  void initState() {
    super.initState();
    ref.read(outputRouteSyncProvider);
    if (widget.sweepsResetLeftovers) {
      unawaited(_sweepResetLeftovers());
    }
    _settingsTimeout = Timer(_settingsWait, _showApp);
    ref.listenManual<AsyncValue<AppSettings>>(appSettingsProvider, (
      AsyncValue<AppSettings>? _,
      AsyncValue<AppSettings> settings,
    ) {
      if (settings.hasValue || settings.hasError) {
        _showApp();
      }
    }, fireImmediately: true);
  }

  Future<void> _sweepResetLeftovers() async {
    try {
      await (await ref.read(resetLeftoverSweepProvider.future)).sweep();
    } on Exception catch (error) {
      debugPrint('Reset leftovers were not checked: $error');
    }
  }

  @override
  void dispose() {
    _settingsTimeout?.cancel();
    super.dispose();
  }

  void _showApp() {
    if (_settingsReady || !mounted) {
      return;
    }
    _settingsTimeout?.cancel();
    if (isDesktopPlatform(defaultTargetPlatform)) {
      ref.listenManual<Appearance>(
        appearanceProvider,
        (Appearance? _, Appearance appearance) =>
            unawaited(setWindowAppearance(appearance)),
        fireImmediately: true,
      );
    }
    setState(() => _settingsReady = true);
  }

  @override
  Widget build(BuildContext context) {
    if (!_settingsReady) {
      final Color paper = switch (View.of(context)
          .platformDispatcher
          .platformBrightness) {
        Brightness.dark => FieldNotesColors.dark.panelTop,
        Brightness.light => FieldNotesColors.light.panelTop,
      };
      return ColoredBox(color: paper, child: const SizedBox.expand());
    }
    return MaterialApp(
      title: 'Field Notes',
      debugShowCheckedModeBanner: false,
      theme: fieldNotesTheme(),
      darkTheme: fieldNotesTheme(brightness: Brightness.dark),
      themeMode: switch (ref.watch(appearanceProvider)) {
        Appearance.light => ThemeMode.light,
        Appearance.dark => ThemeMode.dark,
        Appearance.system => ThemeMode.system,
      },
      builder: FieldNotesApp._appBuilder,
      home: const OnboardingHost(child: AppShell()),
    );
  }
}

class AppTextScale extends ConsumerWidget {
  const AppTextScale({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final double factor = ref.watch(textScaleProvider);
    final MediaQueryData ambient = MediaQuery.of(context);
    return MediaQuery(
      data: ambient.copyWith(
        textScaler: ComposedTextScaler(ambient.textScaler, factor),
      ),
      child: child,
    );
  }
}

class ComposedTextScaler extends TextScaler {
  const ComposedTextScaler(this.ambient, this.factor);

  final TextScaler ambient;
  final double factor;

  @override
  double scale(double fontSize) => ambient.scale(fontSize * factor);

  @override
  // ignore: deprecated_member_use
  double get textScaleFactor => ambient.textScaleFactor * factor;

  @override
  bool operator ==(Object other) {
    return other is ComposedTextScaler &&
        other.ambient == ambient &&
        other.factor == factor;
  }

  @override
  int get hashCode => Object.hash(ambient, factor);
}
