import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import 'glass_surface.dart';

const double sharedBackdropScale = 0.25;

@immutable
final class SharedBackdropLook {
  const SharedBackdropLook({
    required this.sigma,
    this.saturation = 1,
    this.saturatesFirst = true,
  });

  final double sigma;
  final double saturation;
  final bool saturatesFirst;

  ui.ImageFilter get filter => filterAt(1);

  ui.ImageFilter filterAt(double scale, {TileMode? tileMode}) {
    final double spread = sigma * scale;
    final ui.ImageFilter blur = ui.ImageFilter.blur(
      sigmaX: spread,
      sigmaY: spread,
      tileMode: tileMode,
    );
    if (saturation == 1) {
      return blur;
    }
    final ColorFilter colour = ColorFilter.matrix(
      glassSaturationMatrix(saturation),
    );
    return saturatesFirst
        ? ui.ImageFilter.compose(outer: blur, inner: colour)
        : ui.ImageFilter.compose(outer: colour, inner: blur);
  }

  @override
  bool operator ==(Object other) =>
      other is SharedBackdropLook &&
      other.sigma == sigma &&
      other.saturation == saturation &&
      other.saturatesFirst == saturatesFirst;

  @override
  int get hashCode => Object.hash(sigma, saturation, saturatesFirst);
}

const SharedBackdropLook glassSurfaceLook = SharedBackdropLook(
  sigma: glassBlurSigma,
  saturation: glassSaturation,
);

final class SharedBackdropCopy {
  const SharedBackdropCopy._({required this.images, required this.source});

  final Map<SharedBackdropLook, ui.Image> images;
  final RenderBox source;

  ui.Image? imageFor(SharedBackdropLook look) => images[look];

  void _dispose() {
    for (final ui.Image image in images.values) {
      image.dispose();
    }
  }
}

class SharedBackdrop extends StatefulWidget {
  const SharedBackdrop({super.key, required this.child});

  final Widget child;

  static SharedBackdropState? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_SharedBackdropScope>()?.state;

  @override
  State<SharedBackdrop> createState() => SharedBackdropState();
}

class SharedBackdropState extends State<SharedBackdrop> {
  final ValueNotifier<SharedBackdropCopy?> _copy =
      ValueNotifier<SharedBackdropCopy?>(null);
  final Map<SharedBackdropLook, int> _panesByLook = <SharedBackdropLook, int>{};
  _RenderBackdropSource? _source;
  bool _copyScheduled = false;
  int _copies = 0;

  int get debugCopies => _copies;

  ValueListenable<SharedBackdropCopy?> get copy => _copy;

  bool get holdsCopy => _copy.value != null;

  void _join(SharedBackdropLook look) {
    final int panes = _panesByLook[look] ?? 0;
    _panesByLook[look] = panes + 1;
    if (panes == 0 && holdsCopy && _copy.value!.imageFor(look) == null) {
      _scheduleCopy();
    }
  }

  void _leave(SharedBackdropLook look) {
    final int panes = _panesByLook[look] ?? 0;
    if (panes <= 1) {
      _panesByLook.remove(look);
    } else {
      _panesByLook[look] = panes - 1;
    }
  }

  void _sourcePainted(_RenderBackdropSource source) {
    _source = source;
    _scheduleCopy();
  }

  void _scheduleCopy() {
    if (_copyScheduled) {
      return;
    }
    _copyScheduled = true;
    SchedulerBinding.instance.addPostFrameCallback(_takeCopy);
  }

  void _takeCopy(Duration _) {
    _copyScheduled = false;
    final _RenderBackdropSource? source = _source;
    if (!mounted ||
        source == null ||
        !source.attached ||
        source.size.isEmpty ||
        !source._painted) {
      return;
    }
    final double scale =
        View.of(context).devicePixelRatio * sharedBackdropScale;
    final Map<SharedBackdropLook, ui.Image> images = source._blurredCopies(
      pixelRatio: scale,
      looks: <SharedBackdropLook>{glassSurfaceLook, ..._panesByLook.keys},
    );
    _copies++;
    final SharedBackdropCopy? old = _copy.value;
    _copy.value = SharedBackdropCopy._(images: images, source: source);
    old?._dispose();
    if (old == null) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _copy.value?._dispose();
    _copy.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return _SharedBackdropScope(
      state: this,
      ready: holdsCopy,
      child: widget.child,
    );
  }
}

class _SharedBackdropScope extends InheritedWidget {
  const _SharedBackdropScope({
    required this.state,
    required this.ready,
    required super.child,
  });

  final SharedBackdropState state;
  final bool ready;

  @override
  bool updateShouldNotify(_SharedBackdropScope oldWidget) =>
      oldWidget.ready != ready || !identical(oldWidget.state, state);
}

class SharedBackdropSource extends SingleChildRenderObjectWidget {
  const SharedBackdropSource({super.key, required Widget super.child});

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderBackdropSource(SharedBackdrop.maybeOf(context));

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    (renderObject as _RenderBackdropSource).scope = SharedBackdrop.maybeOf(
      context,
    );
  }
}

class _RenderBackdropSource extends RenderProxyBox {
  _RenderBackdropSource(this.scope);

  SharedBackdropState? scope;

  bool get _painted => layer != null;

  @override
  bool get isRepaintBoundary => true;

  @override
  void paint(PaintingContext context, Offset offset) {
    super.paint(context, offset);
    scope?._sourcePainted(this);
  }

  Map<SharedBackdropLook, ui.Image> _blurredCopies({
    required double pixelRatio,
    required Set<SharedBackdropLook> looks,
  }) {
    final OffsetLayer surface = layer! as OffsetLayer;
    final ui.Image small = surface.toImageSync(
      Offset.zero & size,
      pixelRatio: pixelRatio,
    );
    try {
      return Map<SharedBackdropLook, ui.Image>.unmodifiable(
        <SharedBackdropLook, ui.Image>{
          for (final SharedBackdropLook look in looks)
            look: _blurredOnce(
              small,
              look.filterAt(pixelRatio, tileMode: TileMode.clamp),
            ),
        },
      );
    } finally {
      small.dispose();
    }
  }
}

ui.Image _blurredOnce(ui.Image small, ui.ImageFilter filter) {
  final ui.PictureRecorder recorder = ui.PictureRecorder();
  ui.Canvas(recorder)
      .drawImage(small, Offset.zero, Paint()..imageFilter = filter);
  final ui.Picture picture = recorder.endRecording();
  try {
    return picture.toImageSync(small.width, small.height);
  } finally {
    picture.dispose();
  }
}

class SharedBackdropPane extends StatelessWidget {
  const SharedBackdropPane({
    super.key,
    required this.child,
    required this.look,
    this.borderRadius = BorderRadius.zero,
  });

  final Widget child;
  final SharedBackdropLook look;
  final BorderRadius borderRadius;

  @override
  Widget build(BuildContext context) {
    final SharedBackdropState? scope = SharedBackdrop.maybeOf(context);
    return ClipRRect(
      borderRadius: borderRadius,
      child: scope == null
          ? BackdropFilter(filter: look.filter, child: child)
          : SharedBackdropPaint(scope: scope, look: look, child: child),
    );
  }
}

class SharedBackdropPaint extends SingleChildRenderObjectWidget {
  const SharedBackdropPaint({
    super.key,
    required this.scope,
    required this.look,
    required Widget super.child,
  });

  final SharedBackdropState scope;
  final SharedBackdropLook look;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderBackdropPaint(scope: scope, look: look);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    (renderObject as _RenderBackdropPaint)
      ..scope = scope
      ..look = look;
  }
}

class _RenderBackdropPaint extends RenderProxyBox {
  _RenderBackdropPaint({required this._scope, required this._look});

  SharedBackdropState _scope;
  SharedBackdropLook _look;
  bool _blursItsOwnBackdrop = true;
  final LayerHandle<BackdropFilterLayer> _ownBackdrop =
      LayerHandle<BackdropFilterLayer>();

  set scope(SharedBackdropState value) {
    if (identical(value, _scope)) {
      return;
    }
    if (attached) {
      _stopWatching();
    }
    _scope = value;
    if (attached) {
      _startWatching();
    }
    _copyChanged();
  }

  set look(SharedBackdropLook value) {
    if (value == _look) {
      return;
    }
    if (attached) {
      _scope._leave(_look);
      _scope._join(value);
    }
    _look = value;
    _copyChanged();
  }

  bool get _lacksCopy => _scope.copy.value?.imageFor(_look) == null;

  void _startWatching() {
    _scope.copy.addListener(_copyChanged);
    _scope._join(_look);
  }

  void _stopWatching() {
    _scope.copy.removeListener(_copyChanged);
    _scope._leave(_look);
  }

  void _copyChanged() {
    if (_lacksCopy != _blursItsOwnBackdrop) {
      _blursItsOwnBackdrop = _lacksCopy;
      markNeedsCompositingBitsUpdate();
    }
    markNeedsPaint();
  }

  @override
  bool get alwaysNeedsCompositing => _blursItsOwnBackdrop;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _startWatching();
    _blursItsOwnBackdrop = _lacksCopy;
  }

  @override
  void detach() {
    _stopWatching();
    super.detach();
  }

  @override
  void dispose() {
    _ownBackdrop.layer = null;
    super.dispose();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_blursItsOwnBackdrop) {
      final BackdropFilterLayer own = _ownBackdrop.layer ??=
          BackdropFilterLayer();
      own.filter = _look.filter;
      context.pushLayer(own, super.paint, offset);
      return;
    }
    _ownBackdrop.layer = null;
    final SharedBackdropCopy copy = _scope.copy.value!;
    final ui.Image image = copy.imageFor(_look)!;
    if (copy.source.attached && !size.isEmpty) {
      final RenderBox source = copy.source;
      final Rect under = MatrixUtils.transformRect(
        getTransformTo(source),
        Offset.zero & size,
      );
      final double across = image.width / source.size.width;
      final double down = image.height / source.size.height;
      context.canvas.drawImageRect(
        image,
        Rect.fromLTRB(
          under.left * across,
          under.top * down,
          under.right * across,
          under.bottom * down,
        ),
        offset & size,
        Paint()..filterQuality = FilterQuality.medium,
      );
    }
    super.paint(context, offset);
  }
}
