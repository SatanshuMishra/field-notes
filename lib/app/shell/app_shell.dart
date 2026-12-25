import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:field_notes/data/sync/engine/sync_status.dart';
import 'package:field_notes/design/motion/petal_drift.dart';
import 'package:field_notes/design/tokens/tokens.dart';
import 'package:field_notes/domain/models/day.dart';
import 'package:field_notes/domain/mood/flower_kind.dart';
import 'package:field_notes/features/capture/core/capture.dart';
import 'package:field_notes/features/capture/voice/voice_peaks_backfill.dart';
import 'package:field_notes/features/garden/model/year_meadow_providers.dart';
import 'package:field_notes/features/onboarding/onboarding_controller.dart';
import 'package:field_notes/features/reminders/reminder_lifecycle.dart';
import 'package:field_notes/features/settings/sections/sync_storage_section.dart';
import 'package:field_notes/features/settings/settings_controller.dart';
import 'package:field_notes/features/settings/settings_providers.dart';
import 'package:field_notes/features/settings/widgets/settings_tabs.dart';
import 'package:field_notes/features/sound/sound_providers.dart';
import 'package:field_notes/features/today/today.dart';
import 'package:field_notes/features/updates/ui/update_greeting.dart';
import 'package:field_notes/features/updates/ui/update_rail_chip.dart';
import 'package:field_notes/features/updates/update_providers.dart';
import 'package:field_notes/state/journal_providers.dart';
import 'package:field_notes/state/settings_section_request.dart';
import 'package:field_notes/state/shell_navigation.dart';
import 'package:field_notes/state/sync_providers.dart';

import 'bottom_bar_shell.dart';
import 'phone_bottom_bar.dart';
import 'shell_content.dart';
import 'shell_destination.dart';
import 'shell_layout.dart';
import 'sidebar_shell.dart';

class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key, this.onCapturePressed, this.onSoundPressed});

  final VoidCallback? onCapturePressed;
  final VoidCallback? onSoundPressed;

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  bool? _pendingSidebarCollapsed;

  void _select(ShellDestination destination) {
    ref.read(shellNavigationProvider.notifier).select(destination);
  }

  void _onBottomBarPop(bool didPop, Object? result) {
    if (!didPop) {
      ref.read(shellNavigationProvider.notifier).back();
    }
  }

  Future<void> _openCapture() async {
    await openCapture(context, ref, date: ref.read(todayDateProvider));
  }

  Future<void> _toggleSound() async {
    final bool next = !ref.read(soundEnabledProvider);
    final SettingsWriteResult result = await ref
        .read(settingsControllerProvider)
        .setSoundEnabled(next);
    if (result is SettingsWriteFailed) {
      debugPrint('Sound toggle failed: ${result.message}');
    }
  }

  Future<void> _setSidebarCollapsed(bool collapsed) async {
    setState(() => _pendingSidebarCollapsed = collapsed);
    final SettingsWriteResult result = await ref
        .read(settingsControllerProvider)
        .setSidebarCollapsed(collapsed);
    if (result is SettingsWriteFailed) {
      debugPrint('Sidebar setting failed: ${result.message}');
    }
  }

  bool _sidebarCollapsed() {
    ref.listen<bool>(sidebarCollapsedProvider, (bool? _, bool stored) {
      if (stored == _pendingSidebarCollapsed) {
        setState(() => _pendingSidebarCollapsed = null);
      }
    });
    return _pendingSidebarCollapsed ?? ref.watch(sidebarCollapsedProvider);
  }

  FlowerKind? _todayFlower() {
    final String today = ref.watch(todayDateProvider);
    return ref.watch(
      dayForDateProvider(today)
          .select((AsyncValue<Day?> day) => day.value?.mood?.flower),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ShellLayout layout = resolveShellLayout(Theme.of(context).platform);
    final ShellDestination selected = ref.watch(shellNavigationProvider);
    final VoidCallback onCapture = widget.onCapturePressed ?? _openCapture;
    final VoidCallback onSound = widget.onSoundPressed ?? _toggleSound;
    final bool obscured =
        ref.watch(onboardingControllerProvider) is! OnboardingFlowHidden;
    final FlowerKind? flower = _todayFlower();
    final bool updateAvailable = ref.watch(updateNoticeProvider) != null;
    final int? meadowNeedsPick = ref.watch(meadowNeedsPickProvider);
    final Widget body = ShellContent(destination: selected);
    final Widget shell = switch (layout) {
      ShellLayout.sidebar => SidebarShell(
        destinations: ShellDestination.primary,
        selected: selected,
        onSelect: _select,
        onSound: onSound,
        soundOn: ref.watch(soundEnabledProvider),
        collapsed: _sidebarCollapsed(),
        railOnly: windowForcesSidebarRail(MediaQuery.sizeOf(context).width),
        onCollapsedChanged: _setSidebarCollapsed,
        syncStatus: (BuildContext context, bool collapsed) =>
            SidebarSyncStatus(collapsed: collapsed),
        updateNotice: updateAvailable
            ? (BuildContext context, bool collapsed) =>
                  UpdateRailChip(collapsed: collapsed)
            : null,
        settingsBadge: updateAvailable,
        meadowNeedsPick: meadowNeedsPick,
        body: body,
        obscured: obscured,
      ),
      ShellLayout.bottomBar => PopScope<Object?>(
        canPop: obscured || selected == ShellDestination.today,
        onPopInvokedWithResult: obscured ? null : _onBottomBarPop,
        child: MeadowNeedsPickScope(
          year: meadowNeedsPick,
          child: BottomBarShell(
            destinations: ShellDestination.primary,
            selected: selected,
            onSelect: _select,
            onCapture: onCapture,
            body: body,
            obscured: obscured,
            settingsBadge: updateAvailable,
          ),
        ),
      ),
    };

    return ReminderLifecycle(
      child: VoicePeaksBackfill(
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            shell,
            if (!obscured && selected != ShellDestination.garden)
              IgnorePointer(
                child: ExcludeFocus(child: PetalDrift(flower: flower)),
              ),
            const UpdateGreeting(),
          ],
        ),
      ),
    );
  }
}

typedef SidebarSyncWords = ({String headline, String? detail});

SidebarSyncWords sidebarSyncWords(SyncStatus status, DateTime now) =>
    switch (status) {
      SyncedStatus(:final DateTime at) => (
        headline: 'Synced',
        detail: shortSyncTime(at, now),
      ),
      OfflineStatus() => (headline: 'Offline', detail: 'will sync later'),
      AttentionStatus(
        reason: AttentionReason.unreachable ||
            AttentionReason.newServerUnreachable,
      ) =>
        (headline: "Can't reach server", detail: null),
      AttentionStatus(:final AttentionReason reason) => (
        headline: 'Needs attention',
        detail: reason.label,
      ),
      SyncingStatus() ||
      PausedStatus() ||
      WaitingStatus() ||
      UploadingStatus() ||
      NotSyncedYetStatus() => (headline: status.label(now), detail: null),
    };

class SidebarSyncStatus extends ConsumerWidget {
  const SidebarSyncStatus({super.key, required this.collapsed});

  final bool collapsed;

  void _openSyncSettings(WidgetRef ref) {
    ref
        .read(settingsSectionRequestProvider.notifier)
        .request(SettingsTab.syncStorage);
    ref
        .read(shellNavigationProvider.notifier)
        .select(ShellDestination.settings);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(syncEnabledProvider).value != true) {
      return const SizedBox.shrink();
    }
    final SyncStatus? status = ref.watch(syncStatusProvider).value;
    if (status == null) {
      return const SizedBox.shrink();
    }
    return SyncClockRefresh(
      builder: (BuildContext context) {
        final SidebarSyncWords words = sidebarSyncWords(
          status,
          DateTime.now().toUtc(),
        );
        return SidebarSyncBox(
          headline: words.headline,
          detail: words.detail,
          tone: syncStatusTone(status, context.colors),
          busy: status is SyncingStatus,
          collapsed: collapsed,
          onPressed: () => _openSyncSettings(ref),
        );
      },
    );
  }
}
