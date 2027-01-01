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

  Color flatColourThrough(Color flat) {
    if (saturation == 1) {
      return flat;
    }
    final List<double> matrix = glassSaturationMatrix(saturation);
    double channel(int row) =>
        (matrix[row * 5] * flat.r +
                matrix[row * 5 + 1] * flat.g +
                matrix[row * 5 + 2] * flat.b)
            .clamp(0.0, 1.0);
    return flat.withValues(
      red: channel(0),
      green: channel(1),
      blue: channel(2),
    );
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

  static SharedBackdropState? findOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_SharedBackdropScope>()?.state;

  @override
  State<SharedBackdrop> createState() => SharedBackdropState();
}

class SharedBackdropState extends State<SharedBackdrop> {
  final ValueNotifier<SharedBackdropCopy?> _copy =
      ValueNotifier<SharedBackdropCopy?>(null);
  final ValueNotifier<double> _sceneShade = ValueNotifier<double>(0);
  final Map<SharedBackdropLook, int> _panesByLook = <SharedBackdropLook, int>{};
  _RenderBackdropSource? _source;
  Set<SharedBackdropLook> _held = const <SharedBackdropLook>{};
  bool _copyScheduled = false;
  int _copies = 0;

  int get debugCopies => _copies;

  ValueListenable<SharedBackdropCopy?> get copy => _copy;

  bool get holdsCopy => _copy.value != null;

  ValueListenable<double> get sceneShade => _sceneShade;

  void shadeScene(double shade) => _sceneShade.value = shade;

  bool holds(SharedBackdropLook look) => _held.contains(look);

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
    final Set<SharedBackdropLook> held = Set<SharedBackdropLook>.unmodifiable(
      images.keys,
    );
    if (!setEquals(held, _held)) {
      setState(() => _held = held);
    }
  }

  @override
  void dispose() {
    _copy.value?._dispose();
    _copy.dispose();
    _sceneShade.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return _SharedBackdropScope(state: this, looks: _held, child: widget.child);
  }
}

class _SharedBackdropScope extends InheritedWidget {
  const _SharedBackdropScope({
    required this.state,
    required this.looks,
    required super.child,
  });

  final SharedBackdropState state;
  final Set<SharedBackdropLook> looks;

  @override
  bool updateShouldNotify(_SharedBackdropScope oldWidget) =>
      !setEquals(oldWidget.looks, looks) || !identical(oldWidget.state, state);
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

class SharedBackdropPane extends StatefulWidget {
  const SharedBackdropPane({
    super.key,
    required this.child,
    required this.look,
    this.borderRadius = BorderRadius.zero,
    this.layerBelow,
  });

  final Widget child;
  final SharedBackdropLook look;
  final BorderRadius borderRadius;
  final Color? layerBelow;

  @override
  State<SharedBackdropPane> createState() => _SharedBackdropPaneState();
}

class _SharedBackdropPaneState extends State<SharedBackdropPane> {
  final GlobalKey _content = GlobalKey();
  SharedBackdropState? _scope;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final SharedBackdropState? scope = SharedBackdrop.maybeOf(context);
    if (!identical(scope, _scope)) {
      _scope?._leave(widget.look);
      scope?._join(widget.look);
      _scope = scope;
    }
  }

  @override
  void didUpdateWidget(SharedBackdropPane oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.look != widget.look) {
      _scope?._leave(oldWidget.look);
      _scope?._join(widget.look);
    }
  }

  @override
  void dispose() {
    _scope?._leave(widget.look);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final SharedBackdropState? scope = _scope;
    final Widget content = KeyedSubtree(key: _content, child: widget.child);
    return ClipRRect(
      borderRadius: widget.borderRadius,
      child: scope != null && scope.holds(widget.look)
          ? SharedBackdropPaint(
              scope: scope,
              look: widget.look,
              layerBelow: widget.layerBelow,
              child: content,
            )
          : BackdropFilter(filter: widget.look.filter, child: content),
    );
  }
}

class SharedBackdropPaint extends SingleChildRenderObjectWidget {
  const SharedBackdropPaint({
    super.key,
    required this.scope,
    required this.look,
    this.layerBelow,
    required Widget super.child,
  });

  final SharedBackdropState scope;
  final SharedBackdropLook look;
  final Color? layerBelow;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderBackdropPaint(scope: scope, look: look, layerBelow: layerBelow);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    (renderObject as _RenderBackdropPaint)
      ..scope = scope
      ..look = look
      ..layerBelow = layerBelow;
  }
}

class _RenderBackdropPaint extends RenderProxyBox {
  _RenderBackdropPaint({
    required this._scope,
    required this._look,
    required this._layerBelow,
  });

  SharedBackdropState _scope;
  SharedBackdropLook _look;
  Color? _layerBelow;

  set scope(SharedBackdropState value) {
    if (identical(value, _scope)) {
      return;
    }
    if (attached) {
      _scope.copy.removeListener(markNeedsPaint);
      value.copy.addListener(markNeedsPaint);
    }
    _scope = value;
    markNeedsPaint();
  }

  set look(SharedBackdropLook value) {
    if (value == _look) {
      return;
    }
    _look = value;
    markNeedsPaint();
  }

  set layerBelow(Color? value) {
    if (value == _layerBelow) {
      return;
    }
    _layerBelow = value;
    markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _scope.copy.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _scope.copy.removeListener(markNeedsPaint);
    super.detach();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final SharedBackdropCopy? copy = _scope.copy.value;
    final ui.Image? image = copy?.imageFor(_look);
    if (copy != null &&
        image != null &&
        copy.source.attached &&
        !size.isEmpty) {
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
      final Color? layerBelow = _layerBelow;
      if (layerBelow != null) {
        context.canvas.drawRect(
          offset & size,
          Paint()..color = _look.flatColourThrough(layerBelow),
        );
      }
    }
    super.paint(context, offset);
  }
}
