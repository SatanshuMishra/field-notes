import 'dart:io';

import 'package:field_notes/app/theme/app_theme.dart';
import 'package:field_notes/design/tokens/tokens.dart';
import 'package:field_notes/design/widgets/widgets.dart';
import 'package:field_notes/domain/models/models.dart';
import 'package:field_notes/features/entry_cards/cards/note_body.dart';
import 'package:field_notes/features/entry_cards/cards/voice_body.dart';
import 'package:field_notes/features/entry_cards/compact/compact_log_card.dart';
import 'package:field_notes/features/entry_cards/compact/log_actions_pill.dart';
import 'package:field_notes/features/entry_cards/media/media_resolver.dart';
import 'package:field_notes/features/note_engine/note_engine.dart'
    show NoteReaderView;
import 'package:field_notes/features/note_engine/render/render_note_view.dart'
    show NoteViewBody, RenderNoteView;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/note_editor_driver.dart';
import '../support/entry_cards_harness.dart';
import '../support/fake_audio_player.dart';

const String _photoReference = '0123456789ab';
const String _longLead = 'The peonies finally opened along the back fence.';
const String _longSnippet =
    'I stood there with my coffee for a long while and watched the bees '
    'work the blooms.';

int _at(int hour, int minute) =>
    DateTime(2025, 7, 2, hour, minute).millisecondsSinceEpoch;

Entry _entry({
  required EntryType type,
  String id = 'e1',
  String? textContent,
  String? mediaId,
  String? thumbnailMediaId,
  int? durationMs,
  int? createdAt,
}) {
  final int at = createdAt ?? _at(8, 30);
  return Entry(
    id: id,
    dayId: 'd1',
    type: type,
    textContent: textContent,
    mediaId: mediaId,
    thumbnailMediaId: thumbnailMediaId,
    durationMs: durationMs,
    createdAt: at,
    updatedAt: at,
  );
}

String _longNoteText() {
  final String body = '$_longLead $_longSnippet ${'Petals everywhere. ' * 10}';
  final String text = body.substring(0, 300);
  return '$text\n![peonies](photo/$_photoReference "right medium")';
}

FakeMediaResolver _resolverWithPhoto() {
  final Directory dir = Directory.systemTemp.createTempSync('compact-card');
  final File file = File('${dir.path}/wide.png')
    ..writeAsBytesSync(widePngBytes());
  return FakeMediaResolver()..set(
    _photoReference,
    ResolvedMedia.available(
      blob: blobOf(id: _photoReference, relPath: 'wide.png'),
      file: file,
    ),
  );
}

Widget _host(Widget card) {
  return MaterialApp(
    home: Scaffold(
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: <Widget>[card],
      ),
    ),
  );
}

String _visibleText(WidgetTester tester) => tester
    .renderObject<RenderNoteView>(
      find.descendant(
        of: find.byType(NoteReaderView),
        matching: find.byType(NoteViewBody),
      ),
    )
    .visibleText
    .text;

const String _dayStamp = '8:30 AM · morning · note';

Future<void> _pumpDayCardOn(
  WidgetTester tester,
  TargetPlatform platform,
) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pumpWidget(
    MaterialApp(
      theme: fieldNotesTheme(platform: platform),
      home: Scaffold(
        body: ListView(
          padding: const EdgeInsets.all(24),
          children: <Widget>[
            CompactLogCard(
              entry: _entry(type: EntryType.text, textContent: 'A short one.'),
              resolver: FakeMediaResolver(),
              density: CompactLogDensity.day,
              onOpen: () {},
              onEdit: () {},
              onDelete: () {},
            ),
          ],
        ),
      ),
    ),
  );
  await tester.pump();
}

Future<double> _dayStampGapOn(
  WidgetTester tester,
  TargetPlatform platform,
) async {
  await _pumpDayCardOn(tester, platform);
  final double cardTop = tester
      .getTopLeft(
        find.descendant(
          of: find.byType(CompactLogCard),
          matching: find.byType(StickerCard),
        ),
      )
      .dy;
  return tester.getTopLeft(find.text(_dayStamp)).dy - cardTop;
}

void main() {
  testWidgets('a short note card draws through the engine and stays tap to '
      'open', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1200, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    int opens = 0;
    await tester.pumpWidget(
      _host(
        CompactLogCard(
          entry: _entry(
            type: EntryType.text,
            textContent: 'the harbour at dawn',
          ),
          resolver: FakeMediaResolver(),
          density: CompactLogDensity.feed,
          onOpen: () => opens++,
          onEdit: () {},
          onDelete: () {},
        ),
      ),
    );
    await tester.pump();

    final Finder reader = find.descendant(
      of: find.byType(CompactLogCard),
      matching: find.byType(NoteReaderView),
    );
    expect(reader, findsOneWidget);
    final Finder ignoring = find.ancestor(
      of: reader,
      matching: find.byWidgetPredicate(
        (Widget w) => w is IgnorePointer && w.ignoring,
      ),
    );
    expect(
      find.descendant(of: find.byType(CompactLogCard), matching: ignoring),
      findsWidgets,
    );

    await NoteEditorDriver(tester)
        .press(reader, const Duration(milliseconds: 110));
    await tester.pump(const Duration(milliseconds: 500));

    expect(opens, 1);

    await tester.pumpWidget(
      _host(
        CompactLogCard(
          entry: _entry(type: EntryType.text, textContent: _longNoteText()),
          resolver: FakeMediaResolver(),
          density: CompactLogDensity.feed,
          onOpen: () {},
          onEdit: () {},
          onDelete: () {},
        ),
      ),
    );
    await tester.pump();

    expect(find.byType(NoteReaderView), findsNothing);
    expect(find.textContaining(_longLead), findsOneWidget);
  });

  testWidgets('a long note card shows its opening, thumbnail and Read', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _host(
        CompactLogCard(
          entry: _entry(type: EntryType.text, textContent: _longNoteText()),
          resolver: _resolverWithPhoto(),
          density: CompactLogDensity.feed,
          onOpen: () {},
          onEdit: () {},
          onDelete: () {},
        ),
      ),
    );
    await tester.pump();

    expect(find.byKey(compactLogTitleKey), findsNothing);
    expect(find.textContaining(_longLead), findsOneWidget);
    expect(find.textContaining('I stood there with my coffee'), findsOneWidget);
    expect(find.byKey(compactLogThumbnailKey), findsOneWidget);
    expect(find.text('Read ›'), findsOneWidget);
    expect(find.byType(NoteBody), findsNothing);
  });

  testWidgets('a short note card shows the note in full with no meta row', (
    WidgetTester tester,
  ) async {
    const String note =
        'Watered the basil and the tomatoes before the heat of noon!!';
    expect(note.length, 60);
    await tester.pumpWidget(
      _host(
        CompactLogCard(
          entry: _entry(type: EntryType.text, textContent: note),
          resolver: FakeMediaResolver(),
          density: CompactLogDensity.feed,
          onOpen: () {},
          onEdit: () {},
          onDelete: () {},
        ),
      ),
    );
    await tester.pump();

    expect(find.byType(NoteBody), findsOneWidget);
    expect(find.byType(NoteReaderView), findsOneWidget);
    expect(
      tester.widget<NoteReaderView>(find.byType(NoteReaderView)).source,
      note,
    );
    expect(_visibleText(tester), note);
    expect(find.byKey(compactLogOpenLabelKey), findsNothing);
    expect(find.byKey(compactLogThumbnailKey), findsNothing);
  });

  testWidgets('tapping the card body opens the log', (
    WidgetTester tester,
  ) async {
    int opens = 0;
    await tester.pumpWidget(
      _host(
        CompactLogCard(
          entry: _entry(type: EntryType.text, textContent: _longNoteText()),
          resolver: _resolverWithPhoto(),
          density: CompactLogDensity.day,
          onOpen: () => opens++,
          onEdit: () {},
          onDelete: () {},
        ),
      ),
    );
    await tester.pump();

    await tester.tap(find.textContaining(_longLead));
    await tester.pump();

    expect(opens, 1);
  });

  testWidgets("tapping a short note's text opens the log", (
    WidgetTester tester,
  ) async {
    const String note = 'Made soup. Small and good and entirely enough.';
    int opens = 0;
    await tester.pumpWidget(
      _host(
        CompactLogCard(
          entry: _entry(type: EntryType.text, textContent: note),
          resolver: FakeMediaResolver(),
          density: CompactLogDensity.feed,
          onOpen: () => opens++,
          onEdit: () {},
          onDelete: () {},
        ),
      ),
    );
    await tester.pump();

    await NoteEditorDriver(tester)
        .press(find.byType(NoteReaderView), const Duration(milliseconds: 110));
    await tester.pump(const Duration(milliseconds: 500));

    expect(opens, 1);
  });

  testWidgets('the voice play control plays in place without opening the log', (
    WidgetTester tester,
  ) async {
    int opens = 0;
    final FakeEntryAudioPlayer player = FakeEntryAudioPlayer();
    final FakeMediaResolver resolver = FakeMediaResolver()
      ..set(
        'aud',
        ResolvedMedia.available(
          blob: blobOf(id: 'aud', relPath: 'a.m4a', kind: MediaKind.audio),
          file: File('/tmp/a.m4a'),
        ),
      );
    await tester.pumpWidget(
      _host(
        CompactLogCard(
          entry: _entry(
            type: EntryType.voice,
            mediaId: 'aud',
            durationMs: 65000,
          ),
          resolver: resolver,
          density: CompactLogDensity.feed,
          onOpen: () => opens++,
          onDelete: () {},
          audioPlayerFactory: () => player,
        ),
      ),
    );
    await tester.pump();

    expect(find.byType(VoiceBody), findsOneWidget);
    await tester.tap(
      find.descendant(
        of: find.byType(VoiceBody),
        matching: find.byKey(const ValueKey<String>('voice-play-toggle')),
      ),
    );
    await tester.pump();

    expect(player.playCalls, 1);
    expect(opens, 0);
  });

  testWidgets('a video card shows its poster and Watch and invents no title', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _host(
        CompactLogCard(
          entry: _entry(
            type: EntryType.video,
            mediaId: 'vid',
            thumbnailMediaId: 'poster',
            durationMs: 83000,
            createdAt: _at(21, 20),
          ),
          resolver: FakeMediaResolver(),
          density: CompactLogDensity.feed,
          onOpen: () {},
          onDelete: () {},
        ),
      ),
    );
    await tester.pump();

    expect(find.textContaining('A video from'), findsNothing);
    expect(find.byKey(compactLogTitleKey), findsNothing);
    expect(find.text('Watch ›'), findsOneWidget);
    expect(find.text('1:23'), findsOneWidget);
    expect(find.byKey(compactLogThumbnailKey), findsOneWidget);
    expect(
      tester.getSize(find.byKey(compactLogThumbnailKey)),
      const Size(104, 64),
    );
  });

  testWidgets('the day density stamps the type inline and does not tilt', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _host(
        CompactLogCard(
          entry: _entry(
            type: EntryType.text,
            id: 'tilted',
            textContent: 'A short one.',
          ),
          resolver: FakeMediaResolver(),
          density: CompactLogDensity.day,
          onOpen: () {},
          onEdit: () {},
          onDelete: () {},
        ),
      ),
    );
    await tester.pump();

    expect(find.text('8:30 AM · morning · note'), findsOneWidget);
    expect(find.text('NOTE'), findsNothing);
    final Iterable<Transform> transforms = tester.widgetList<Transform>(
      find.descendant(
        of: find.byType(CompactLogCard),
        matching: find.byType(Transform),
      ),
    );
    for (final Transform transform in transforms) {
      expect(transform.transform.entry(0, 1), 0);
      expect(transform.transform.entry(1, 0), 0);
    }
  });

  testWidgets('a card drawn without actions shows no open or more button at '
      'any density', (WidgetTester tester) async {
    for (final CompactLogDensity density in CompactLogDensity.values) {
      for (final CompactLogActions actions in CompactLogActions.values) {
        await tester.pumpWidget(
          _host(
            CompactLogCard(
              key: ValueKey<String>('$density $actions'),
              entry: _entry(type: EntryType.text, textContent: 'A short one.'),
              resolver: FakeMediaResolver(),
              density: density,
              actions: actions,
              onOpen: () {},
              onEdit: () {},
              onDelete: () {},
            ),
          ),
        );
        await tester.pump();

        final Matcher drawn = actions == CompactLogActions.shown
            ? findsOneWidget
            : findsNothing;
        expect(
          find.byKey(logActionsMoreKey),
          drawn,
          reason: '$density $actions',
        );
        expect(find.byType(LogCardActions), drawn, reason: '$density $actions');
      }
    }
  });

  testWidgets('the day stamp is written as large as the day kicker', (
    WidgetTester tester,
  ) async {
    await _pumpDayCardOn(tester, TargetPlatform.android);

    final TextStyle? style = tester.widget<Text>(find.text(_dayStamp)).style;
    expect(style?.fontFamily, TypographyTokens.stampAccent.fontFamily);
    expect(style?.fontSize, TypographyTokens.stampAccent.fontSize);
  });

  testWidgets('a phone keeps the day stamp as close to the card top as a Mac', (
    WidgetTester tester,
  ) async {
    final double macGap = await _dayStampGapOn(tester, TargetPlatform.macOS);
    final double phoneGap = await _dayStampGapOn(
      tester,
      TargetPlatform.android,
    );

    expect(phoneGap, closeTo(macGap, 1));
  });
}
