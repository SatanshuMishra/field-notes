import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:field_notes/data/updates/update_record_store.dart';
import 'package:field_notes/domain/settings/settings.dart';
import 'package:field_notes/domain/updates/updates.dart';
import 'package:field_notes/features/updates/update_controller.dart';
import 'package:field_notes/features/updates/update_providers.dart';
import 'package:field_notes/state/installed_app_provider.dart';
import 'package:field_notes/state/settings_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

final DateTime _checkedAt = DateTime(2026, 10, 11, 7);

final ReleaseInfo _release = ReleaseInfo(
  version: AppVersion.tryParse('1.13.0')!,
  tag: 'v1.13.0',
  publishedAt: DateTime.utc(2026, 10, 10, 12),
  notes: ReleaseNotes.empty,
  pageUrl: Uri.parse(
    'https://github.com/SatanshuMishra/field-notes/releases/tag/v1.13.0',
  ),
  assets: const <ReleaseAsset>[],
);

final class _HeldInstaller implements UpdateInstaller {
  final StreamController<InstallEvent> events =
      StreamController<InstallEvent>();

  @override
  InstallRoute get route => InstallRoute.restartInPlace;

  @override
  Stream<InstallEvent> install(ReleaseInfo release) => events.stream;
}

final class _NoRelease implements ReleaseSource {
  const _NoRelease();

  @override
  Future<ReleaseLookup> latest() async => const NoRelease();
}

ProviderContainer _availableController(
  FakeAsync async,
  _HeldInstaller installer,
) {
  final ProviderContainer container = ProviderContainer(
    overrides: [
      installedAppProvider.overrideWith(
        (Ref ref) async => const InstalledApp(version: '1.12.0'),
      ),
      updateRecordStoreProvider.overrideWithValue(
        MemoryUpdateRecordStore(
          UpdateRecord(lastCheckedAt: _checkedAt, lastAvailable: _release),
        ),
      ),
      releaseSourceProvider.overrideWithValue(const _NoRelease()),
      updateClockProvider.overrideWithValue(
        () => _checkedAt.add(async.elapsed),
      ),
      appSettingsProvider.overrideWith(
        (Ref ref) => Stream<AppSettings>.value(
          AppSettings.defaults.copyWith(checkForUpdatesAutomatically: false),
        ),
      ),
      updateInstallerProvider.overrideWith(
        (Ref ref) async => installer as UpdateInstaller,
      ),
    ],
  );
  container.listen<UpdateStatus>(
    updateControllerProvider,
    (UpdateStatus? previous, UpdateStatus next) {},
  );
  async.elapse(Duration.zero);
  return container;
}

void main() {
  test('pressing Update answers at once with Getting ready', () {
    fakeAsync((FakeAsync async) {
      final _HeldInstaller installer = _HeldInstaller();
      final ProviderContainer container = _availableController(
        async,
        installer,
      );
      expect(
        container.read(updateControllerProvider),
        UpdateAvailable(_release, _checkedAt),
      );

      unawaited(container.read(updateControllerProvider.notifier).install());

      final UpdateStatus pressed = container.read(updateControllerProvider);
      expect(
        pressed,
        UpdateDownloading(_release, null, stage: DownloadStage.preparing),
      );
      expect((pressed as UpdateDownloading).stage, DownloadStage.preparing);
      expect(pressed.fraction, isNull);

      async.elapse(Duration.zero);
      expect(
        container.read(updateControllerProvider),
        UpdateDownloading(_release, null, stage: DownloadStage.preparing),
      );

      unawaited(installer.events.close());
      async.elapse(Duration.zero);
      container.dispose();
    });
  });

  test('checking the download is its own stage', () {
    fakeAsync((FakeAsync async) {
      final _HeldInstaller installer = _HeldInstaller();
      final ProviderContainer container = _availableController(
        async,
        installer,
      );
      unawaited(container.read(updateControllerProvider.notifier).install());
      async.elapse(Duration.zero);

      installer.events.add(const InstallDownloading(50, 100));
      async.elapse(Duration.zero);
      expect(
        container.read(updateControllerProvider),
        UpdateDownloading(_release, 0.5),
      );
      expect(
        (container.read(updateControllerProvider) as UpdateDownloading).stage,
        DownloadStage.downloading,
      );

      installer.events.add(const InstallVerifying());
      async.elapse(Duration.zero);
      expect(
        container.read(updateControllerProvider),
        UpdateDownloading(_release, 0.5, stage: DownloadStage.verifying),
      );

      unawaited(installer.events.close());
      async.elapse(Duration.zero);
      container.dispose();
    });
  });
}
