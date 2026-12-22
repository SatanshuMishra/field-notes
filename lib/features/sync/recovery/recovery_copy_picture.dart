import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:field_notes/design/flowers/hand_drawn_bloom.dart';
import 'package:field_notes/design/flowers/hand_drawn_bloom_painter.dart';
import 'package:field_notes/design/tokens/field_notes_colors.dart';
import 'package:field_notes/design/tokens/typography.dart';
import 'package:field_notes/domain/mood/flower_kind.dart';
import 'package:field_notes/features/sync/recovery/recovery_copy_text.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

const String recoveryPictureWordmark = 'field notes';
const double recoveryPictureWidth = 540;
const double recoveryPicturePixelRatio = 2;

const FieldNotesColors _paper = FieldNotesColors.light;
const double _margin = 44;
const double _bloomTop = 40;
const double _bloomSize = 46;
const double _bloomToWordmark = 12;
const double _cardTop = 112;
const double _cardPadding = 28;
const double _cardPaddingBottom = 26;
const double _cardGap = 22;
const double _cardRadius = 16;
const double _cardBorder = 1.5;
const Offset _cardShadowOffset = Offset(3, 3);
const double _columnGap = 20;
const double _numberWidth = 18;
const double _numberToWord = 12;
const double _wordRowGap = 12;
const double _labelColumn = 72;
const double _infoRowGap = 6;
const double _cardToFooter = 30;
const double _footerBottom = 36;
const double _dashLength = 4;
const double _dashGap = 3;

final TextStyle _wordmarkStyle = TextStyle(
  fontFamily: TypographyTokens.accent,
  fontSize: 30,
  fontWeight: FontWeight.w700,
  height: 1,
  color: _paper.accentInk,
);
final TextStyle _titleStyle = TextStyle(
  fontFamily: TypographyTokens.serif,
  fontSize: 32,
  fontWeight: FontWeight.w500,
  height: 1.1,
  color: _paper.ink,
);
final TextStyle _numberStyle = TextStyle(
  fontFamily: TypographyTokens.sans,
  fontSize: 13,
  height: 1.2,
  color: _paper.inkSoft,
);
final TextStyle _wordStyle = TextStyle(
  fontFamily: TypographyTokens.serif,
  fontSize: 22,
  height: 1.2,
  color: _paper.ink,
);
final TextStyle _labelStyle = TextStyle(
  fontFamily: TypographyTokens.sans,
  fontSize: 14,
  height: 1.4,
  color: _paper.inkSoft,
);
final TextStyle _valueStyle = _labelStyle.copyWith(
  fontWeight: FontWeight.w600,
  color: _paper.ink,
);
final TextStyle _privateStyle = TextStyle(
  fontFamily: TypographyTokens.sans,
  fontSize: 13.5,
  height: 1.55,
  fontWeight: FontWeight.w600,
  color: _paper.ink,
);
final TextStyle _howToUseStyle = _privateStyle.copyWith(
  fontWeight: FontWeight.w400,
  color: _paper.inkSoft,
);

@immutable
final class RecoveryPictureText {
  const RecoveryPictureText({
    required this.text,
    required this.style,
    required this.topLeft,
    required this.maxWidth,
    required this.baseline,
    this.alignRight = false,
  });

  final String text;
  final TextStyle style;
  final Offset topLeft;
  final double maxWidth;
  final double baseline;
  final bool alignRight;
}

@immutable
final class RecoveryPictureDrawing {
  RecoveryPictureDrawing({
    required this.size,
    required this.bloom,
    required this.card,
    required this.ruleY,
    required List<RecoveryPictureText> texts,
  }) : texts = List<RecoveryPictureText>.unmodifiable(texts);

  final Size size;
  final Rect bloom;
  final RRect card;
  final double ruleY;
  final List<RecoveryPictureText> texts;

  List<String> get shownTexts =>
      List<String>.unmodifiable(texts.map((RecoveryPictureText t) => t.text));

  void paint(Canvas canvas) {
    _paintPaper(canvas);
    _paintBloom(canvas);
    _paintCard(canvas);
    _paintRule(canvas);
    for (final RecoveryPictureText text in texts) {
      _paintText(canvas, text);
    }
  }

  void _paintPaper(Canvas canvas) {
    final Rect whole = Offset.zero & size;
    canvas.drawRect(
      whole,
      Paint()
        ..shader = ui.Gradient.linear(
          whole.topCenter,
          whole.bottomCenter,
          <Color>[_paper.panelTop, _paper.panelBottom],
        ),
    );
  }

  void _paintBloom(Canvas canvas) {
    canvas.save();
    canvas.translate(bloom.left, bloom.top);
    HandDrawnBloomPainter(
      marks: handDrawnFlowerHead(FlowerKind.peony),
      viewBox: const Size.square(handDrawnHeadViewBox),
    ).paint(canvas, bloom.size);
    canvas.restore();
  }

  void _paintCard(Canvas canvas) {
    canvas.drawRRect(
      card.shift(_cardShadowOffset),
      Paint()..color = _paper.shadow.withValues(alpha: 0.2),
    );
    canvas.drawRRect(card, Paint()..color = _paper.cardBright);
    canvas.drawRRect(
      card,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = _cardBorder
        ..color = _paper.line,
    );
  }

  void _paintRule(Canvas canvas) {
    final Paint dash = Paint()
      ..strokeWidth = _cardBorder
      ..color = _paper.line.withValues(alpha: 0.85);
    final double start = card.left + _cardPadding;
    final double end = card.right - _cardPadding;
    for (double x = start; x < end; x += _dashLength + _dashGap) {
      canvas.drawLine(
        Offset(x, ruleY),
        Offset(math.min(x + _dashLength, end), ruleY),
        dash,
      );
    }
  }

  void _paintText(Canvas canvas, RecoveryPictureText text) {
    final TextPainter painter = _laidOut(
      text.text,
      text.style,
      text.maxWidth,
      alignRight: text.alignRight,
    );
    try {
      painter.paint(canvas, text.topLeft);
    } finally {
      painter.dispose();
    }
  }
}

TextPainter _laidOut(
  String text,
  TextStyle style,
  double maxWidth, {
  bool alignRight = false,
}) => TextPainter(
  text: TextSpan(text: text, style: style),
  textDirection: TextDirection.ltr,
  textAlign: alignRight ? TextAlign.right : TextAlign.left,
)..layout(minWidth: alignRight ? maxWidth : 0, maxWidth: maxWidth);

final class _Measured {
  _Measured(String text, TextStyle style, double maxWidth)
    : this._(text, style, maxWidth, _laidOut(text, style, maxWidth));

  _Measured._(this.text, this.style, this.maxWidth, TextPainter painter)
    : height = painter.height,
      width = painter.width,
      ascent = painter.computeDistanceToActualBaseline(
        TextBaseline.alphabetic,
      ) {
    painter.dispose();
  }

  final String text;
  final TextStyle style;
  final double maxWidth;
  final double height;
  final double width;
  final double ascent;

  RecoveryPictureText at(Offset topLeft, {bool alignRight = false}) =>
      RecoveryPictureText(
        text: text,
        style: style,
        topLeft: topLeft,
        maxWidth: maxWidth,
        baseline: topLeft.dy + ascent,
        alignRight: alignRight,
      );

  RecoveryPictureText onBaseline(
    double left,
    double baseline, {
    bool alignRight = false,
  }) => at(Offset(left, baseline - ascent), alignRight: alignRight);
}

RecoveryPictureDrawing recoveryPictureDrawing(RecoveryCopyContent content) {
  const double cardLeft = _margin;
  const double cardRight = recoveryPictureWidth - _margin;
  const double innerLeft = cardLeft + _cardPadding;
  const double innerWidth = cardRight - _cardPadding - innerLeft;
  const double columnWidth = (innerWidth - _columnGap) / 2;
  const double wordWidth = columnWidth - _numberWidth - _numberToWord;
  const double footerWidth = recoveryPictureWidth - 2 * _margin;
  final List<RecoveryPictureText> texts = <RecoveryPictureText>[];

  final Rect bloom = Rect.fromLTWH(_margin, _bloomTop, _bloomSize, _bloomSize);
  final _Measured wordmark = _Measured(
    recoveryPictureWordmark,
    _wordmarkStyle,
    footerWidth - _bloomSize - _bloomToWordmark,
  );
  texts.add(
    wordmark.at(
      Offset(
        bloom.right + _bloomToWordmark,
        bloom.center.dy - wordmark.height / 2,
      ),
    ),
  );

  double y = _cardTop + _cardPadding;
  final _Measured title = _Measured(recoveryCopyTitle, _titleStyle, innerWidth);
  texts.add(title.at(Offset(innerLeft, y)));
  y += title.height + _cardGap;

  for (int row = 0; row < recoveryColumnLength; row++) {
    double rowHeight = 0;
    final List<_Measured> rowWords = <_Measured>[];
    for (int column = 0; column < 2; column++) {
      final _Measured word = _Measured(
        content.words[column * recoveryColumnLength + row],
        _wordStyle,
        wordWidth,
      );
      rowWords.add(word);
      rowHeight = math.max(rowHeight, word.height);
    }
    final double baseline =
        y + rowWords.map((_Measured w) => w.ascent).reduce(math.max);
    for (int column = 0; column < 2; column++) {
      final double columnLeft = innerLeft + column * (columnWidth + _columnGap);
      final _Measured number = _Measured(
        '${column * recoveryColumnLength + row + 1}',
        _numberStyle,
        _numberWidth,
      );
      texts
        ..add(number.onBaseline(columnLeft, baseline, alignRight: true))
        ..add(
          rowWords[column].onBaseline(
            columnLeft + _numberWidth + _numberToWord,
            baseline,
          ),
        );
    }
    y += rowHeight + (row == recoveryColumnLength - 1 ? 0 : _wordRowGap);
  }

  y += _cardGap;
  final double ruleY = y;
  y += _cardBorder + _cardGap;

  final List<(String, String)> details = <(String, String)>[
    (recoveryServerLabel, content.server),
    (recoverySavedLabel, content.savedDate),
  ];
  for (int index = 0; index < details.length; index++) {
    final (String label, String value) = details[index];
    final _Measured labelText = _Measured(label, _labelStyle, _labelColumn);
    final _Measured valueText = _Measured(
      value,
      _valueStyle,
      innerWidth - _labelColumn,
    );
    texts
      ..add(labelText.at(Offset(innerLeft, y)))
      ..add(valueText.at(Offset(innerLeft + _labelColumn, y)));
    y += math.max(labelText.height, valueText.height);
    if (index < details.length - 1) {
      y += _infoRowGap;
    }
  }
  final RRect card = RRect.fromLTRBR(
    cardLeft,
    _cardTop,
    cardRight,
    y + _cardPaddingBottom,
    const Radius.circular(_cardRadius),
  );

  y = card.bottom + _cardToFooter;
  for (final (String line, TextStyle style) in <(String, TextStyle)>[
    (recoveryKeepPrivateLine, _privateStyle),
    (recoveryHowToUseLine, _howToUseStyle),
  ]) {
    final _Measured footer = _Measured(line, style, footerWidth);
    texts.add(footer.at(Offset(_margin, y)));
    y += footer.height;
  }

  return RecoveryPictureDrawing(
    size: Size(recoveryPictureWidth, (y + _footerBottom).ceilToDouble()),
    bloom: bloom,
    card: card,
    ruleY: ruleY,
    texts: texts,
  );
}

final class RecoveryPictureException implements Exception {
  const RecoveryPictureException(this.message);

  final String message;

  @override
  String toString() => 'RecoveryPictureException: $message';
}

Future<Uint8List> recoveryPicturePng(RecoveryCopyContent content) async {
  final RecoveryPictureDrawing drawing = recoveryPictureDrawing(content);
  final int width = (drawing.size.width * recoveryPicturePixelRatio).round();
  final int height = (drawing.size.height * recoveryPicturePixelRatio).round();
  final ui.PictureRecorder recorder = ui.PictureRecorder();
  final Canvas canvas = Canvas(recorder)
    ..scale(recoveryPicturePixelRatio)
    ..drawColor(_paper.panelTop, BlendMode.src);
  drawing.paint(canvas);
  final ui.Picture picture = recorder.endRecording();
  final ui.Image image;
  try {
    image = await picture.toImage(width, height);
  } finally {
    picture.dispose();
  }
  try {
    final ByteData? png = await image.toByteData(
      format: ui.ImageByteFormat.png,
    );
    if (png == null) {
      throw const RecoveryPictureException(
        'The recovery phrase picture could not be encoded as a PNG.',
      );
    }
    return png.buffer.asUint8List(png.offsetInBytes, png.lengthInBytes);
  } finally {
    image.dispose();
  }
}
