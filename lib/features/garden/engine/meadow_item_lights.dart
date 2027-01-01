import 'package:field_notes/features/garden/engine/meadow_light.dart';
import 'package:field_notes/features/garden/engine/meadow_season_art.dart';
import 'package:field_notes/features/garden/scene/meadow_palette.dart';

const int _groups = 4;

typedef MeadowItemLight = ({
  MeadowPalette palette,
  MeadowLight light,
  MeadowSeasonTurn turn,
});

class MeadowItemLights {
  List<MeadowItemLight> _held = const <MeadowItemLight>[];
  int _due = 0;

  MeadowItemLight of(int part) => _held[part % _groups];

  void take(MeadowItemLight lit, {required bool eased}) {
    final List<MeadowItemLight> held = _held;
    _held = List<MeadowItemLight>.unmodifiable(<MeadowItemLight>[
      for (int i = 0; i < _groups; i++)
        if (!eased || held.isEmpty || i == _due || _isSame(held[i], lit))
          lit
        else
          held[i],
    ]);
    _due = (_due + 1) % _groups;
  }

  bool _isSame(MeadowItemLight held, MeadowItemLight lit) =>
      held.palette == lit.palette && held.turn.moment == lit.turn.moment;
}
