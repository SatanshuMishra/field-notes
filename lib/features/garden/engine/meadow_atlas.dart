import 'package:field_notes/features/garden/engine/meadow_masks.dart';
import 'package:field_notes/features/garden/model/meadow_year.dart';
import 'package:field_notes/features/garden/scene/meadow_plants.dart';

const double _pocketLift = 8;

sealed class MeadowItem {
  const MeadowItem();
}

final class MeadowGrassItem extends MeadowItem {
  const MeadowGrassItem(this.band);

  final MeadowGrassMasks band;
}

final class MeadowSlabItem extends MeadowItem {
  const MeadowSlabItem(this.slab);

  final MeadowSlabMasks slab;
}

final class MeadowPlantRun extends MeadowItem {
  const MeadowPlantRun(this.run);

  final List<MeadowPlant> run;
}

final class MeadowPocketItem extends MeadowItem {
  const MeadowPocketItem(this.pocket);

  final MeadowMistPocket pocket;
}

final class MeadowSpruceItem extends MeadowItem {
  const MeadowSpruceItem(this.spruce);

  final MeadowSpruceMask spruce;
}

class MeadowItemOrder {
  MeadowItemOrder(this.masks, this.plants);

  final MeadowMasks masks;
  final MeadowPlants plants;
  MeadowWindow? _heaviest;
  List<MeadowItem>? _items;

  late final Map<int, MeadowPlant> plantsByDay =
      Map<int, MeadowPlant>.unmodifiable(<int, MeadowPlant>{
        for (final MeadowPlant plant in plants.plants) plant.dayIndex: plant,
      });

  List<MeadowItem> itemsFor(MeadowWindow? heaviest) {
    final List<MeadowItem>? cached = _items;
    if (cached != null && _heaviest == heaviest) {
      return cached;
    }
    final List<MeadowItem> items = _sorted(heaviest);
    _items = items;
    _heaviest = heaviest;
    return items;
  }

  List<MeadowItem> _sorted(MeadowWindow? heaviest) {
    final double? pocketKey = _pocketKey(heaviest);
    final MeadowSpruceMask? spruce = masks.spruce;
    final List<(double, Object)> keyed = <(double, Object)>[
      for (final MeadowGrassMasks band in masks.grass) (band.sortKey, band),
      for (final MeadowSlabMasks slab in masks.trees) (slab.sortKey, slab),
      for (final MeadowPlant plant in plants.plants)
        if (!plant.hidden) (plant.y, plant),
      if (pocketKey != null)
        for (final MeadowMistPocket pocket in plants.pockets)
          (pocketKey, pocket),
      if (spruce != null) (spruce.sortKey, spruce),
    ];
    final List<int> order = List<int>.generate(keyed.length, (int i) => i)
      ..sort((int a, int b) {
        final int byKey = keyed[a].$1.compareTo(keyed[b].$1);
        return byKey != 0 ? byKey : a.compareTo(b);
      });
    final List<MeadowItem> items = <MeadowItem>[];
    List<MeadowPlant> run = <MeadowPlant>[];
    for (final int index in order) {
      final Object entry = keyed[index].$2;
      if (entry is MeadowPlant) {
        run.add(entry);
        continue;
      }
      if (run.isNotEmpty) {
        items.add(MeadowPlantRun(List<MeadowPlant>.unmodifiable(run)));
        run = <MeadowPlant>[];
      }
      items.add(switch (entry) {
        final MeadowGrassMasks band => MeadowGrassItem(band),
        final MeadowSlabMasks slab => MeadowSlabItem(slab),
        final MeadowMistPocket pocket => MeadowPocketItem(pocket),
        final MeadowSpruceMask spruce => MeadowSpruceItem(spruce),
        _ => throw StateError('Unknown meadow item $entry'),
      });
    }
    if (run.isNotEmpty) {
      items.add(MeadowPlantRun(List<MeadowPlant>.unmodifiable(run)));
    }
    return List<MeadowItem>.unmodifiable(items);
  }

  double? _pocketKey(MeadowWindow? heaviest) {
    if (heaviest == null || plants.pockets.isEmpty) {
      return null;
    }
    final List<double> rows = <double>[
      for (final MeadowPlant plant in plants.plants)
        if (plant.dayIndex >= heaviest.first && plant.dayIndex <= heaviest.last)
          plant.y,
    ];
    if (rows.isEmpty) {
      return null;
    }
    return rows.reduce((double a, double b) => a + b) / rows.length +
        _pocketLift;
  }
}
