import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:field_notes/features/data/export_delivery.dart';
import 'package:field_notes/features/note_engine/platform/android_clipboard_image.dart';
import 'package:field_notes/features/note_engine/platform/image_pasteboard.dart';

const String pictureSaverChannelName = 'field_notes/picture_saver';
const String writePngMethod = 'writePng';
const String savePictureMethod = 'savePicture';
const String pictureBytesArgument = 'bytes';
const String pictureNameArgument = 'name';
const String pictureSaveDialogTitle = 'Save a picture';
const String pictureMime = 'image/png';

enum PictureSaveOutcome { saved, dismissed, failed }

abstract interface class MeadowPictureOut {
  Future<bool> copyPng(Uint8List png);

  Future<PictureSaveOutcome> savePng(Uint8List png, String fileName);
}

typedef PictureFileSaver = Future<Uri?> Function({
  required String fileName,
  required Uint8List bytes,
  required WindowsOptions windowsOptions,
});

Future<Uri?> _saveWithDialog({
  required String fileName,
  required Uint8List bytes,
  required WindowsOptions windowsOptions,
}) => FilePicker.saveFile(
  dialogTitle: pictureSaveDialogTitle,
  fileName: fileName,
  bytes: bytes,
  mimeType: pictureMime,
  type: FileType.custom,
  allowedExtensions: const <String>['png'],
  windowsOptions: windowsOptions,
);

Future<WindowsOptions> _unownedDialog() async => const WindowsOptions();

final class PlatformMeadowPictureOut implements MeadowPictureOut {
  const PlatformMeadowPictureOut({
    required this.platform,
    this.pasteboard = const MethodChannel(imagePasteboardChannelName),
    this.androidClipboard = const MethodChannel(
      androidClipboardImageChannelName,
    ),
    this.pictureSaver = const MethodChannel(pictureSaverChannelName),
    this.saveFile = _saveWithDialog,
    this.windowsOptions = _unownedDialog,
  });

  final TargetPlatform platform;
  final MethodChannel pasteboard;
  final MethodChannel androidClipboard;
  final MethodChannel pictureSaver;
  final PictureFileSaver saveFile;
  final Future<WindowsOptions> Function() windowsOptions;

  @override
  Future<bool> copyPng(Uint8List png) async {
    final MethodChannel? channel = switch (platform) {
      TargetPlatform.macOS || TargetPlatform.windows => pasteboard,
      TargetPlatform.android => androidClipboard,
      TargetPlatform.iOS ||
      TargetPlatform.linux ||
      TargetPlatform.fuchsia => null,
    };
    if (channel == null) {
      return false;
    }
    final bool? written = await channel.invokeMethod<bool>(
      writePngMethod,
      <String, Object?>{pictureBytesArgument: png},
    );
    return written ?? false;
  }

  @override
  Future<PictureSaveOutcome> savePng(Uint8List png, String fileName) async {
    switch (platform) {
      case TargetPlatform.macOS:
      case TargetPlatform.windows:
        final Uri? saved = await saveFile(
          fileName: fileName,
          bytes: png,
          windowsOptions: await windowsOptions(),
        );
        return saved == null
            ? PictureSaveOutcome.dismissed
            : PictureSaveOutcome.saved;
      case TargetPlatform.android:
        final bool? saved = await pictureSaver.invokeMethod<bool>(
          savePictureMethod,
          <String, Object?>{
            pictureBytesArgument: png,
            pictureNameArgument: fileName,
          },
        );
        return saved == true
            ? PictureSaveOutcome.saved
            : PictureSaveOutcome.failed;
      case TargetPlatform.iOS:
      case TargetPlatform.linux:
      case TargetPlatform.fuchsia:
        return PictureSaveOutcome.failed;
    }
  }
}

PlatformMeadowPictureOut platformMeadowPictureOut(TargetPlatform platform) =>
    PlatformMeadowPictureOut(
      platform: platform,
      windowsOptions: platform == TargetPlatform.windows
          ? dialogOwnedByAppWindow
          : _unownedDialog,
    );

final Provider<MeadowPictureOut> meadowPictureOutProvider =
    Provider<MeadowPictureOut>(
      (Ref ref) => platformMeadowPictureOut(defaultTargetPlatform),
    );
