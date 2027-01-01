import 'package:field_notes/app/theme/app_theme.dart';
import 'package:field_notes/design/settings_fields/settings_text_field.dart';
import 'package:field_notes/features/sync/ui/numbered_words.dart';
import 'package:field_notes/features/sync/ui/pairing_word_fields.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

const double _width = 360;
const List<String> _eightWords = <String>[
  'amber',
  'birch',
  'cedar',
  'daisy',
  'ember',
  'fern',
  'grove',
  'heath',
];
const List<String> _twelveWords = <String>[
  ..._eightWords,
  'iris',
  'juniper',
  'kelp',
  'larch',
];

Key _wordKey(int position) => ValueKey<String>('word-$position');

Widget _host(Widget child) => MaterialApp(
  debugShowCheckedModeBanner: false,
  theme: fieldNotesTheme(platform: TargetPlatform.android),
  home: Scaffold(
    body: Align(
      alignment: Alignment.topLeft,
      child: SizedBox(width: _width, child: child),
    ),
  ),
);

Widget _words(List<String> words, int columns) => NumberedColumns(
  columns: columns,
  children: <Widget>[
    for (int index = 0; index < words.length; index++)
      NumberedWordTile(
        key: _wordKey(index + 1),
        position: index + 1,
        word: words[index],
      ),
  ],
);

List<TextEditingController> _controllers(WidgetTester tester, int count) {
  final List<TextEditingController> controllers = <TextEditingController>[
    for (int index = 0; index < count; index++) TextEditingController(),
  ];
  addTearDown(() {
    for (final TextEditingController controller in controllers) {
      controller.dispose();
    }
  });
  return controllers;
}

Finder _box(int number) => find.byWidgetPredicate(
  (Widget widget) =>
      widget is SettingsTextField && widget.semanticLabel == 'Word $number',
);

Finder _editable(int number) =>
    find.descendant(of: _box(number), matching: find.byType(EditableText));

FocusNode _focusOf(WidgetTester tester, int number) =>
    tester.widget<SettingsTextField>(_box(number)).focusNode!;

({int column, int row}) _cell(List<Rect> rects, int index) {
  final List<double> lefts = <double>{
    for (final Rect rect in rects) rect.left,
  }.toList()..sort();
  final int column = lefts.indexOf(rects[index].left);
  final List<double> tops = <double>[
    for (final Rect rect in rects)
      if (rect.left == rects[index].left) rect.top,
  ]..sort();
  return (column: column, row: tops.indexOf(rects[index].top));
}

void _expectDownTheColumns(List<Rect> rects, int perColumn) {
  for (int index = 0; index < rects.length; index++) {
    expect(_cell(rects, index), (
      column: index ~/ perColumn,
      row: index % perColumn,
    ), reason: 'item ${index + 1}');
  }
}

void main() {
  testWidgets('the eight boxes sit where the other device shows the words', (
    WidgetTester tester,
  ) async {
    final List<TextEditingController> controllers = _controllers(tester, 8);
    await tester.pumpWidget(
      _host(
        Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            _words(_eightWords, 2),
            const SizedBox(height: 40),
            PairingWordFields(controllers: controllers),
          ],
        ),
      ),
    );

    final List<Rect> words = <Rect>[
      for (int position = 1; position <= 8; position++)
        tester.getRect(find.byKey(_wordKey(position))),
    ];
    final List<Rect> boxes = <Rect>[
      for (int position = 1; position <= 8; position++)
        tester.getRect(_box(position)),
    ];

    _expectDownTheColumns(words, 4);
    _expectDownTheColumns(boxes, 4);
    for (int index = 0; index < 8; index++) {
      expect(_cell(boxes, index), _cell(words, index));
    }
  });

  testWidgets('next moves down the column', (WidgetTester tester) async {
    final List<TextEditingController> controllers = _controllers(tester, 8);
    await tester.pumpWidget(_host(PairingWordFields(controllers: controllers)));
    await tester.tap(_editable(1));
    await tester.pump();
    expect(_focusOf(tester, 1).hasFocus, isTrue);

    final List<int> visited = <int>[];
    for (int press = 0; press < 4; press++) {
      await tester.testTextInput.receiveAction(TextInputAction.next);
      await tester.pump();
      visited.add(
        <int>[
          for (int number = 1; number <= 8; number++)
            if (_focusOf(tester, number).hasFocus) number,
        ].single,
      );
    }

    expect(visited, <int>[2, 3, 4, 5]);
    final Rect first = tester.getRect(_box(1));
    final Rect fifth = tester.getRect(_box(5));
    expect(fifth.top, first.top);
    expect(fifth.left, greaterThan(tester.getRect(_box(4)).right));
  });

  testWidgets('twelve words run down their columns', (
    WidgetTester tester,
  ) async {
    for (final (int columns, int perColumn) in <(int, int)>[(2, 6), (3, 4)]) {
      await tester.pumpWidget(_host(_words(_twelveWords, columns)));

      final List<Rect> words = <Rect>[
        for (int position = 1; position <= 12; position++)
          tester.getRect(find.byKey(_wordKey(position))),
      ];

      _expectDownTheColumns(words, perColumn);
      expect(
        find.descendant(
          of: find.byKey(_wordKey(perColumn)),
          matching: find.text(_twelveWords[perColumn - 1]),
        ),
        findsOneWidget,
      );
    }
  });

  testWidgets('words pasted on separate lines fill the boxes', (
    WidgetTester tester,
  ) async {
    for (final String lineBreak in <String>['\n', '\r\n']) {
      final List<TextEditingController> controllers = _controllers(tester, 8);
      await tester.pumpWidget(
        _host(PairingWordFields(key: UniqueKey(), controllers: controllers)),
      );

      await tester.enterText(_editable(1), _eightWords.join(lineBreak));
      await tester.pump();

      expect(
        <String>[
          for (final TextEditingController controller in controllers)
            controller.text,
        ],
        _eightWords,
        reason: lineBreak.length == 1 ? 'plain' : 'Windows',
      );
    }
  });
}
