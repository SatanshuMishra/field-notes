import 'dart:io';

import 'package:field_notes/data/journal/application_reset.dart';
import 'package:field_notes/data/media/capture_temp_sweep.dart';
import 'package:field_notes/data/sync/erase/journal_erase_service.dart';
import 'package:field_notes/design/format/plural.dart';
import 'package:field_notes/domain/services/media_store.dart';
import 'package:field_notes/features/data/export_delivery.dart';
import 'package:field_notes/features/data/export_runner.dart';
import 'package:field_notes/features/updates/update_wording.dart';

import 'settings_controller.dart';
import 'settings_data_controller.dart';

const String nothingToFreeUpMessage =
    'Nothing to free up. Every file is still in use.';
const String freeUpSpaceFailedMessage =
    'Free up space failed. Nothing was removed.';
const String resetFailedMessage = 'Reset failed. Nothing was changed.';

String freedSpaceMessage(MediaCollection freed) =>
    'Freed ${sizeText(freed.bytes)}: '
    '${pluralize(freed.files, 'leftover file')} deleted';

Future<MediaCollection> Function() collectorReclaim(MediaStore store) =>
    store.collectGarbage;

class JournalDataController implements SettingsDataController {
  const JournalDataController({
    required this._exportRunner,
    required this._reclaim,
    required this._applicationReset,
    required this._syncOn,
    required this._wipeLocally,
    required this._removeThisDevice,
    required this._eraseEverywhere,
    this._temporaryDirectory,
    this._onError,
  });

  final ExportRunner _exportRunner;
  final Future<MediaCollection> Function() _reclaim;
  final ApplicationReset _applicationReset;
  final bool _syncOn;
  final JournalResetStep _wipeLocally;
  final JournalResetStep _removeThisDevice;
  final JournalResetStep _eraseEverywhere;
  final Future<Directory> Function()? _temporaryDirectory;
  final SettingsErrorHandler? _onError;

  @override
  Future<DataActionResult> export() async {
    try {
      final ExportOutcome outcome = await _exportRunner.run();
      return switch (outcome) {
        ExportDelivered(:final String location) => DataActionSucceeded(
          'Exported to $location',
        ),
        ExportDismissed() => const DataActionDismissed(),
      };
    } catch (error, stackTrace) {
      _onError?.call(error, stackTrace);
      return const DataActionFailed('Export failed. Nothing was written.');
    }
  }

  @override
  Future<DataActionResult> resetApplication(ResetChoice choice) async {
    try {
      await _applicationReset.reset(_journalStepFor(choice));
      return const DataActionSucceeded('');
    } on JournalEraseException catch (error, stackTrace) {
      _onError?.call(error, stackTrace);
      return DataActionFailed(error.message);
    } catch (error, stackTrace) {
      _onError?.call(error, stackTrace);
      return const DataActionFailed(resetFailedMessage);
    }
  }

  JournalResetStep _journalStepFor(ResetChoice choice) {
    if (!_syncOn) {
      return _wipeLocally;
    }
    return switch (choice) {
      ResetChoice.thisDevice => _removeThisDevice,
      ResetChoice.everywhere => _eraseEverywhere,
    };
  }

  @override
  Future<DataActionResult> reclaimSpace() async {
    try {
      final MediaCollection freed =
          await _reclaim() + await _sweepCaptureTemp();
      return DataActionSucceeded(
        freed.files == 0 ? nothingToFreeUpMessage : freedSpaceMessage(freed),
      );
    } catch (error, stackTrace) {
      _onError?.call(error, stackTrace);
      return const DataActionFailed(freeUpSpaceFailedMessage);
    }
  }

  Future<MediaCollection> _sweepCaptureTemp() async {
    final Future<Directory> Function()? temporaryDirectory =
        _temporaryDirectory;
    if (temporaryDirectory == null) {
      return MediaCollection.none;
    }
    return sweepCaptureTemp(await temporaryDirectory());
  }
}
