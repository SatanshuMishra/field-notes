import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import 'glass_surface.dart';

const double sharedBackdropScale = 0.25;

final class SharedBackdropCopy {
  const SharedBackdropCopy._({required this.image, required this.source});

  final ui.Image image;
  final RenderBox source;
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
  _RenderBackdropSource? _waiting;
  int _copies = 0;

  int get debugCopies => _copies;

  ValueListenable<SharedBackdropCopy?> get copy => _copy;

  bool get holdsCopy => _copy.value != null;

  void _sourcePainted(_RenderBackdropSource source) {
    if (_waiting != null) {
      _waiting = source;
      return;
    }
    _waiting = source;
    SchedulerBinding.instance.addPostFrameCallback(_takeCopy);
  }

  void _takeCopy(Duration _) {
    final _RenderBackdropSource? source = _waiting;
    _waiting = null;
    if (!mounted || source == null || !source.attached || source.size.isEmpty) {
      return;
    }
    final double ratio = View.of(context).devicePixelRatio;
    final ui.Image image = source._blurredCopy(
      pixelRatio: ratio * sharedBackdropScale,
    );
    _copies++;
    final bool first = _copy.value == null;
    final SharedBackdropCopy? old = _copy.value;
    _copy.value = SharedBackdropCopy._(image: image, source: source);
    old?.image.dispose();
    if (first) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _copy.value?.image.dispose();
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

  @override
  bool get isRepaintBoundary => true;

  @override
  void paint(PaintingContext context, Offset offset) {
    super.paint(context, offset);
    scope?._sourcePainted(this);
  }

  ui.Image _blurredCopy({required double pixelRatio}) {
    final OffsetLayer surface = layer! as OffsetLayer;
    final ui.Image small = surface.toImageSync(
      Offset.zero & size,
      pixelRatio: pixelRatio,
    );
    try {
      final ui.PictureRecorder recorder = ui.PictureRecorder();
      ui.Canvas(recorder).drawImage(
        small,
        Offset.zero,
        Paint()
          ..imageFilter = glassBackdropFilterAt(
            1,
            blurScale: pixelRatio,
            tileMode: TileMode.clamp,
          ),
      );
      final ui.Picture picture = recorder.endRecording();
      try {
        return picture.toImageSync(small.width, small.height);
      } finally {
        picture.dispose();
      }
    } finally {
      small.dispose();
    }
  }
}

class SharedBackdropPane extends StatelessWidget {
  const SharedBackdropPane({
    super.key,
    required this.child,
    this.borderRadius = BorderRadius.zero,
    this.fallback,
  });

  final Widget child;
  final BorderRadius borderRadius;
  final ui.ImageFilter? fallback;

  @override
  Widget build(BuildContext context) {
    final SharedBackdropState? scope = SharedBackdrop.maybeOf(context);
    return ClipRRect(
      borderRadius: borderRadius,
      child: scope != null && scope.holdsCopy
          ? SharedBackdropPaint(copy: scope.copy, child: child)
          : BackdropFilter(
              filter: fallback ?? glassBackdropFilter,
              child: child,
            ),
    );
  }
}

class SharedBackdropPaint extends SingleChildRenderObjectWidget {
  const SharedBackdropPaint({
    super.key,
    required this.copy,
    required Widget super.child,
  });

  final ValueListenable<SharedBackdropCopy?> copy;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderBackdropPaint(copy);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    (renderObject as _RenderBackdropPaint).copy = copy;
  }
}

class _RenderBackdropPaint extends RenderProxyBox {
  _RenderBackdropPaint(this._copy);

  ValueListenable<SharedBackdropCopy?> _copy;

  set copy(ValueListenable<SharedBackdropCopy?> value) {
    if (identical(value, _copy)) {
      return;
    }
    if (attached) {
      _copy.removeListener(markNeedsPaint);
      value.addListener(markNeedsPaint);
    }
    _copy = value;
    markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _copy.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _copy.removeListener(markNeedsPaint);
    super.detach();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final SharedBackdropCopy? copy = _copy.value;
    if (copy != null && copy.source.attached && !size.isEmpty) {
      final RenderBox source = copy.source;
      final Rect under = MatrixUtils.transformRect(
        getTransformTo(source),
        Offset.zero & size,
      );
      final double across = copy.image.width / source.size.width;
      final double down = copy.image.height / source.size.height;
      context.canvas.drawImageRect(
        copy.image,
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
