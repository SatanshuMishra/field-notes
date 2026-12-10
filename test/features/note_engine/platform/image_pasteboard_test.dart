import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:field_notes/features/garden/platform/meadow_picture_out.dart';
import 'package:field_notes/features/note_engine/platform/image_pasteboard.dart';

const MethodChannel _channel = MethodChannel(imagePasteboardChannelName);

final Uint8List _png = Uint8List.fromList(<int>[
  0x89,
  0x50,
  0x4E,
  0x47,
  0x0D,
  0x0A,
  0x1A,
  0x0A,
  0x00,
]);

List<MethodCall> _mockChannel(Object? Function(MethodCall) answer) {
  final List<MethodCall> calls = <MethodCall>[];
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(_channel, (MethodCall call) async {
        calls.add(call);
        return answer(call);
      });
  addTearDown(
    () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, null),
  );
  return calls;
}

String _block(String project, String header) {
  final int start = project.indexOf(header);
  expect(start, isNot(-1), reason: '$header must exist');
  final int end = project.indexOf('\t\t};', start);
  return project.substring(start, end);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ImagePasteboard', () {
    test(
      'the pasteboard bridge reports file urls, image data and text',
      () async {
        Object? image = <String, Object?>{
          'bytes': Uint8List.fromList(<int>[137, 80, 78, 71]),
          'mime': 'image/png',
        };
        final List<MethodCall> calls = _mockChannel(
          (MethodCall call) => switch (call.method) {
            'contents' => <String, Object?>{
              'paths': <String>['/Users/me/a.png', '/Users/me/b.txt'],
              'imageTypes': <String>['png', 'tiff', 'bmp'],
              'hasText': true,
            },
            'image' => image,
            _ => null,
          },
        );
        const ImagePasteboard pasteboard = ImagePasteboard();

        final PasteboardContents contents = await pasteboard.readContents();
        expect(
          contents,
          const PasteboardContents(
            filePaths: <String>['/Users/me/a.png', '/Users/me/b.txt'],
            imageTypes: <PasteboardImageType>{
              PasteboardImageType.png,
              PasteboardImageType.tiff,
            },
            hasText: true,
          ),
        );
        expect(contents.hasImageData, isTrue);
        expect(calls.map((MethodCall call) => call.method), <String>[
          'contents',
        ]);

        expect(
          await pasteboard.readImage(),
          PastedImage(
            bytes: Uint8List.fromList(<int>[137, 80, 78, 71]),
            mime: 'image/png',
          ),
        );
        expect(calls.map((MethodCall call) => call.method), <String>[
          'contents',
          'image',
        ]);

        image = null;
        expect(await pasteboard.readImage(), isNull);
        expect(calls.map((MethodCall call) => call.method), <String>[
          'contents',
          'image',
          'image',
        ]);
      },
    );

    test('a clipboard holding only a Windows bitmap has image data', () async {
      final List<MethodCall> calls = _mockChannel(
        (MethodCall call) => <String, Object?>{
          'paths': <String>[],
          'imageTypes': <String>['bitmap'],
          'hasText': false,
        },
      );

      final PasteboardContents contents = await const ImagePasteboard()
          .readContents();

      expect(
        contents,
        const PasteboardContents(
          imageTypes: <PasteboardImageType>{PasteboardImageType.bitmap},
        ),
      );
      expect(contents.hasImageData, isTrue);
      expect(calls.single.method, 'contents');
    });

    test('readImageFile converts one file and maps the answer', () async {
      Object? answer = <String, Object?>{
        'bytes': Uint8List.fromList(<int>[1, 2, 3]),
        'mime': 'image/png',
      };
      final List<MethodCall> calls = _mockChannel((MethodCall call) => answer);
      const ImagePasteboard pasteboard = ImagePasteboard();

      expect(
        await pasteboard.readImageFile('/p/IMG_1.HEIC'),
        PastedImage(
          bytes: Uint8List.fromList(<int>[1, 2, 3]),
          mime: 'image/png',
        ),
      );
      expect(calls, hasLength(1));
      expect(calls.single.method, 'imageFile');
      expect(calls.single.arguments, <String, Object?>{
        'path': '/p/IMG_1.HEIC',
      });

      answer = null;
      expect(await pasteboard.readImageFile('/p/IMG_1.HEIC'), isNull);
      expect(calls, hasLength(2));
    });

    test('a missing plugin gives empty contents and no images', () async {
      const ImagePasteboard pasteboard = ImagePasteboard();

      final PasteboardContents contents = await pasteboard.readContents();
      expect(contents, const PasteboardContents());
      expect(contents.hasImageData, isFalse);
      expect(await pasteboard.readImage(), isNull);
      expect(await pasteboard.readImageFile('/p/a.tiff'), isNull);
    });

    test('a platform exception gives empty contents and no images', () async {
      _mockChannel(
        (MethodCall call) => throw PlatformException(code: 'bad-arguments'),
      );
      const ImagePasteboard pasteboard = ImagePasteboard();

      final PasteboardContents contents = await pasteboard.readContents();
      expect(contents, const PasteboardContents());
      expect(contents.hasImageData, isFalse);
      expect(await pasteboard.readImage(), isNull);
      expect(await pasteboard.readImageFile('/p/a.tiff'), isNull);
    });

    test('missing keys default to empty and false', () async {
      _mockChannel((MethodCall call) => <String, Object?>{});

      expect(
        await const ImagePasteboard().readContents(),
        const PasteboardContents(),
      );
      expect(await const ImagePasteboard().readImage(), isNull);
    });

    test('constructing the pasteboard makes no call', () {
      final List<MethodCall> calls = _mockChannel((MethodCall call) => null);

      const ImagePasteboard pasteboard = ImagePasteboard(channel: _channel);

      expect(pasteboard, isNotNull);
      expect(calls, isEmpty);
    });
  });

  group('the meadow picture on macOS', () {
    test(
      'copying hands the pasteboard bridge the PNG and reports its answer',
      () async {
        final List<MethodCall> calls = _mockChannel((MethodCall call) => true);
        const PlatformMeadowPictureOut out = PlatformMeadowPictureOut(
          platform: TargetPlatform.macOS,
        );

        expect(await out.copyPng(_png), isTrue);

        expect(calls, hasLength(1));
        expect(calls.single.method, writePngMethod);
        expect(calls.single.arguments, <String, Object?>{
          pictureBytesArgument: _png,
        });
      },
    );

    test('a refused copy reaches the caller as a platform error', () async {
      _mockChannel(
        (MethodCall call) =>
            throw PlatformException(code: 'bad-arguments', message: 'no PNG'),
      );
      const PlatformMeadowPictureOut out = PlatformMeadowPictureOut(
        platform: TargetPlatform.macOS,
      );

      await expectLater(
        out.copyPng(_png),
        throwsA(
          isA<PlatformException>().having(
            (PlatformException error) => error.code,
            'code',
            'bad-arguments',
          ),
        ),
      );
    });

    test(
      'saving opens the save dialog with the name and reports the outcome',
      () async {
        final List<(String, Uint8List)> asked = <(String, Uint8List)>[];
        Uri? chosen = Uri.file(
          '/Users/me/Pictures/Field Notes meadow 2026.png',
        );
        final PlatformMeadowPictureOut out = PlatformMeadowPictureOut(
          platform: TargetPlatform.macOS,
          saveFile:
              ({
                required String fileName,
                required Uint8List bytes,
                required WindowsOptions windowsOptions,
              }) async {
                asked.add((fileName, bytes));
                return chosen;
              },
        );

        expect(
          await out.savePng(_png, 'Field Notes meadow 2026.png'),
          PictureSaveOutcome.saved,
        );
        chosen = null;
        expect(
          await out.savePng(_png, 'Field Notes meadow 2026.png'),
          PictureSaveOutcome.dismissed,
        );
        expect(asked, <(String, Uint8List)>[
          ('Field Notes meadow 2026.png', _png),
          ('Field Notes meadow 2026.png', _png),
        ]);
      },
    );
  });

  group('macOS pasteboard bridge sources', () {
    final String bridge = File('macos/Runner/ImagePasteboardBridge.swift')
        .readAsStringSync();
    final String window = File('macos/Runner/MainFlutterWindow.swift')
        .readAsStringSync();
    final String project = File('macos/Runner.xcodeproj/project.pbxproj')
        .readAsStringSync();

    test('the bridge reads the pasteboard and converts with ImageIO', () {
      for (final String fragment in <String>[
        '"$imagePasteboardChannelName"',
        '"contents"',
        '"image"',
        '"imageFile"',
        'urlReadingFileURLsOnly',
        'public.jpeg',
        'public.heic',
        'CGImageSourceCreateThumbnailAtIndex',
        'kCGImageSourceThumbnailMaxPixelSize',
        '2048',
        'DispatchQueue.global',
      ]) {
        expect(bridge, contains(fragment));
      }
    });

    test(
      'the bridge writes the PNG it is handed to the general pasteboard',
      () {
        for (final String fragment in <String>[
          'case "$writePngMethod":',
          'arguments["$pictureBytesArgument"] as? FlutterStandardTypedData',
          'isPng(bytes.data)',
          'self.writePng(bytes.data, to: NSPasteboard.general)',
          'pasteboard.clearContents()',
          'pasteboard.setData(png, forType: .png)',
        ]) {
          expect(bridge, contains(fragment));
        }
      },
    );

    test('the window registers the bridge after spell check', () {
      expect(window, contains('ImagePasteboardBridge(messenger:'));
      expect(window, contains('SpellCheckBridge(messenger:'));
    });

    test('the runner target compiles the bridge', () {
      expect(
        project,
        contains(
          'F1E1D0012EA0000100000003 /* ImagePasteboardBridge.swift */ = '
          '{isa = PBXFileReference;',
        ),
      );
      expect(
        _block(project, '\t\t33FAB671232836740065AC1E /* Runner */ = {'),
        contains('F1E1D0012EA0000100000003 /* ImagePasteboardBridge.swift */'),
      );
      expect(
        _block(project, '\t\t33CC10E92044A3C60003C045 /* Sources */ = {'),
        contains(
          'F1E1D0012EA0000100000004 /* ImagePasteboardBridge.swift in Sources */',
        ),
      );
      expect(
        _block(project, '\t\t331C80D1294CF70F00263BE5 /* Sources */ = {'),
        isNot(contains('ImagePasteboardBridge.swift')),
      );
    });
  });
}
