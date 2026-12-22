import 'package:flutter/widgets.dart';

import 'field_notes_colors.dart';

BoxDecoration panelWash(FieldNotesColors colors) => BoxDecoration(
  gradient: LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: <Color>[colors.panelTop, colors.panelBottom],
  ),
);
