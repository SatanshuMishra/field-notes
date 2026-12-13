import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

const double glassSamplingReach = 70;
const int glassSamplingGrid = 32;
const double _onGridTolerance = 1e-6;

const ColorFilter _identityBackdrop = ColorFilter.matrix(<double>[
  1,
  0,
  0,
  0,
  0,
  0,
  1,
  0,
  0,
  0,
  0,
  0,
  1,
  0,
  0,
  0,
  0,
  0,
  1,
  0,
]);

enum _GridSide { before, after }

double _snapOutward(double edge, double devicePixelRatio, _GridSide side) {
  final double cells = edge * devicePixelRatio / glassSamplingGrid;
  final double nearest = cells.roundToDouble();
  final bool onGrid =
      ((cells - nearest) * glassSamplingGrid).abs() <= _onGridTolerance;
  final double snapped = onGrid
      ? nearest
      : switch (side) {
          _GridSide.before => cells.floorToDouble(),
          _GridSide.after => cells.ceilToDouble(),
        };
  return snapped * glassSamplingGrid / devicePixelRatio;
}

Rect glassSamplingBounds(
  Rect area, {
  required double devicePixelRatio,
  double reach = glassSamplingReach,
}) {
  if (!(devicePixelRatio > 0) || !devicePixelRatio.isFinite) {
    throw ArgumentError.value(
      devicePixelRatio,
      'devicePixelRatio',
      'must be a finite number above zero',
    );
  }
  final Rect grown = area.inflate(reach);
  return Rect.fromLTRB(
    _snapOutward(grown.left, devicePixelRatio, _GridSide.before),
    _snapOutward(grown.top, devicePixelRatio, _GridSide.before),
    _snapOutward(grown.right, devicePixelRatio, _GridSide.after),
    _snapOutward(grown.bottom, devicePixelRatio, _GridSide.after),
  );
}

class GlassSamplingRegion extends SingleChildRenderObjectWidget {
  const GlassSamplingRegion({
    super.key,
    required Widget super.child,
    this.reach = glassSamplingReach,
    this.enabled = true,
  });

  final double reach;
  final bool enabled;

  @override
  RenderGlassSamplingRegion createRenderObject(BuildContext context) {
    return RenderGlassSamplingRegion(
      reach: reach,
      enabled: enabled,
      devicePixelRatio: MediaQuery.devicePixelRatioOf(context),
      windowHeight: MediaQuery.sizeOf(context).height,
    );
  }

  @override
  void updateRenderObject(
    BuildContext context,
    RenderGlassSamplingRegion renderObject,
  ) {
    renderObject
      ..reach = reach
      ..enabled = enabled
      ..devicePixelRatio = MediaQuery.devicePixelRatioOf(context)
      ..windowHeight = MediaQuery.sizeOf(context).height;
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(DoubleProperty('reach', reach))
      ..add(FlagProperty('enabled', value: enabled, ifFalse: 'disabled'));
  }
}

class RenderGlassSamplingRegion extends RenderProxyBox {
  RenderGlassSamplingRegion({
    required this._reach,
    required this._enabled,
    required this._devicePixelRatio,
    required this._windowHeight,
    RenderBox? child,
  }) : super(child);

  final LayerHandle<BackdropFilterLayer> _backdrop =
      LayerHandle<BackdropFilterLayer>();

  Rect? _plannedRegion;

  Rect? get lastPaintedRegion {
    final _SamplingClipLayer? clipLayer = layer as _SamplingClipLayer?;
    return clipLayer != null && clipLayer.drewRegion ? _plannedRegion : null;
  }

  double get reach => _reach;
  double _reach;
  set reach(double value) {
    if (value == _reach) {
      return;
    }
    _reach = value;
    markNeedsPaint();
  }

  bool get enabled => _enabled;
  bool _enabled;
  set enabled(bool value) {
    if (value == _enabled) {
      return;
    }
    _enabled = value;
    markNeedsCompositingBitsUpdate();
    markNeedsPaint();
  }

  double get devicePixelRatio => _devicePixelRatio;
  double _devicePixelRatio;
  set devicePixelRatio(double value) {
    if (value == _devicePixelRatio) {
      return;
    }
    _devicePixelRatio = value;
    markNeedsPaint();
  }

  double get windowHeight => _windowHeight;
  double _windowHeight;
  set windowHeight(double value) {
    if (value == _windowHeight) {
      return;
    }
    _windowHeight = value;
    markNeedsPaint();
  }

  @override
  bool get alwaysNeedsCompositing => _enabled;

  bool _fitsHalfTheWindow(Rect region) => region.height <= _windowHeight / 2;

  @override
  void paint(PaintingContext context, Offset offset) {
    final ({Rect local, Rect window})? region = _enabled
        ? _regionFromWindow()
        : null;
    if (region == null || !_fitsHalfTheWindow(region.window)) {
      layer = null;
      _backdrop.layer = null;
      _plannedRegion = null;
      super.paint(context, offset);
      return;
    }
    _plannedRegion = region.window;
    final Rect clip = region.local.shift(offset);
    final _SamplingClipLayer? previous = layer as _SamplingClipLayer?;
    final _SamplingClipLayer clipLayer = previous?.clipRect == clip
        ? previous!
        : _SamplingClipLayer(clip);
    layer = clipLayer;
    context.pushLayer(
      clipLayer,
      _paintBehindBackdrop,
      offset,
      childPaintBounds: clip,
    );
  }

  ({Rect local, Rect window})? _regionFromWindow() {
    final Rect? held = _heldArea();
    if (held == null) {
      return null;
    }
    final Matrix4 toWindow = getTransformTo(null);
    final Offset? translation = MatrixUtils.getAsTranslation(toWindow);
    if (translation == null) {
      final Rect grown = held.inflate(_reach);
      return (local: grown, window: MatrixUtils.transformRect(toWindow, grown));
    }
    final Rect window = glassSamplingBounds(
      held.shift(translation),
      devicePixelRatio: _devicePixelRatio,
      reach: _reach,
    );
    return (local: window.shift(-translation), window: window);
  }

  Rect? _heldArea() {
    final RenderBox? held = child;
    if (held == null || !held.hasSize) {
      return null;
    }
    return _paintedAreaOf(held, Matrix4.identity()) ?? Offset.zero & held.size;
  }

  void _paintBehindBackdrop(PaintingContext context, Offset offset) {
    final BackdropFilterLayer backdrop =
        _backdrop.layer ?? _SamplingBackdropLayer();
    _backdrop.layer = backdrop;
    context.pushLayer(backdrop, super.paint, offset);
  }

  @override
  void dispose() {
    _backdrop.layer = null;
    super.dispose();
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(DoubleProperty('reach', _reach))
      ..add(FlagProperty('enabled', value: _enabled, ifFalse: 'disabled'))
      ..add(DoubleProperty('devicePixelRatio', _devicePixelRatio))
      ..add(DoubleProperty('windowHeight', _windowHeight))
      ..add(DiagnosticsProperty<Rect?>('lastPaintedRegion', lastPaintedRegion));
  }
}

Rect? _paintedAreaOf(RenderBox box, Matrix4 toRegion) {
  if (!_onlyPlacesChildren(box)) {
    return MatrixUtils.transformRect(toRegion, Offset.zero & box.size);
  }
  Rect? area;
  box.visitChildren((RenderObject child) {
    if (child is! RenderBox || !child.hasSize) {
      return;
    }
    final Matrix4 toChild = toRegion.clone();
    box.applyPaintTransform(child, toChild);
    final Rect? childArea = _paintedAreaOf(child, toChild);
    if (childArea != null) {
      area = area?.expandToInclude(childArea) ?? childArea;
    }
  });
  return area;
}

bool _onlyPlacesChildren(RenderBox box) =>
    !box.isRepaintBoundary &&
    switch (box) {
      RenderStack() ||
      RenderFlex() ||
      RenderPadding() ||
      RenderPositionedBox() ||
      RenderConstrainedBox() ||
      RenderLimitedBox() ||
      RenderTransform() ||
      RenderFractionalTranslation() ||
      RenderMouseRegion() ||
      RenderPointerListener() ||
      RenderSemanticsAnnotations() ||
      RenderMetaData() ||
      RenderIgnorePointer() ||
      RenderAbsorbPointer() ||
      RenderExcludeSemantics() ||
      RenderBlockSemantics() ||
      RenderMergeSemantics() ||
      RenderIndexedSemantics() ||
      RenderGlassSamplingRegion() => true,
      _ => false,
    };

bool _composesThroughOffscreen(ContainerLayer layer) => switch (layer) {
  OpacityLayer(:final int? alpha) => alpha != null && alpha < 255,
  ColorFilterLayer() ||
  ImageFilterLayer() ||
  ShaderMaskLayer() ||
  BackdropFilterLayer() => true,
  _ => false,
};

class _SamplingClipLayer extends ClipRectLayer {
  _SamplingClipLayer(Rect region) : super(clipRect: region);

  bool _drewRegion = false;

  bool get drewRegion => _drewRegion;

  @override
  bool get alwaysNeedsAddToScene => true;

  bool get _insideOffscreen {
    for (ContainerLayer? node = parent; node != null; node = node.parent) {
      if (_composesThroughOffscreen(node)) {
        return true;
      }
    }
    return false;
  }

  @override
  void addToScene(ui.SceneBuilder builder) {
    _drewRegion = !_insideOffscreen;
    if (_drewRegion) {
      super.addToScene(builder);
      return;
    }
    engineLayer = null;
    final Layer? backdrop = firstChild;
    if (backdrop is ContainerLayer) {
      backdrop.addChildrenToScene(builder);
    }
  }
}

class _SamplingBackdropLayer extends BackdropFilterLayer {
  _SamplingBackdropLayer()
    : super(filter: _identityBackdrop, blendMode: BlendMode.src);

  @override
  bool get alwaysNeedsAddToScene => true;
}
