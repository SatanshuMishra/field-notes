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

  Rect? _lastPaintedRegion;

  Rect? get lastPaintedRegion => _lastPaintedRegion;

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
      _lastPaintedRegion = null;
      super.paint(context, offset);
      return;
    }
    _lastPaintedRegion = region.window;
    layer = context.pushClipRect(
      needsCompositing,
      offset,
      region.local,
      _paintBehindBackdrop,
      oldLayer: layer as ClipRectLayer?,
    );
  }

  ({Rect local, Rect window}) _regionFromWindow() {
    final Rect bounds = Offset.zero & size;
    final Matrix4 toWindow = getTransformTo(null);
    final Offset? translation = MatrixUtils.getAsTranslation(toWindow);
    if (translation == null) {
      final Rect grown = bounds.inflate(_reach);
      return (local: grown, window: MatrixUtils.transformRect(toWindow, grown));
    }
    final Rect window = glassSamplingBounds(
      bounds.shift(translation),
      devicePixelRatio: _devicePixelRatio,
      reach: _reach,
    );
    return (local: window.shift(-translation), window: window);
  }

  void _paintBehindBackdrop(PaintingContext context, Offset offset) {
    final BackdropFilterLayer backdrop =
        _backdrop.layer ?? BackdropFilterLayer();
    backdrop
      ..filter = _identityBackdrop
      ..blendMode = BlendMode.src;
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
      ..add(
        DiagnosticsProperty<Rect?>('lastPaintedRegion', _lastPaintedRegion),
      );
  }
}
