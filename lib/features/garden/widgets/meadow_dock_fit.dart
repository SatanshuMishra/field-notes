import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

const int meadowDockKeeps = 1;
const int meadowDockGivesWayFirst = 0;

@immutable
class MeadowDockItem {
  const MeadowDockItem({
    required this.forms,
    this.priority = meadowDockKeeps,
    this.leaves = false,
  });

  final List<Widget> forms;
  final int priority;
  final bool leaves;
}

@immutable
class MeadowDockFit {
  const MeadowDockFit._(this._forms);

  MeadowDockFit.widest(int items) : this._(List<int?>.filled(items, 0));

  final List<int?> _forms;

  int? formOf(int item) => _forms[item];

  bool shows(int item) => _forms[item] != null;

  MeadowDockFit _stepped(int item, {required int forms}) {
    final int next = _forms[item]! + 1;
    return MeadowDockFit._(<int?>[
      for (int index = 0; index < _forms.length; index++)
        index == item ? (next < forms ? next : null) : _forms[index],
    ]);
  }

  @override
  bool operator ==(Object other) =>
      other is MeadowDockFit && listEquals(other._forms, _forms);

  @override
  int get hashCode => Object.hashAll(_forms);

  @override
  String toString() => 'MeadowDockFit($_forms)';
}

@immutable
class _FitRule {
  const _FitRule({
    required this.formCounts,
    required this.priorities,
    required this.leaves,
    required this.gap,
    required this.inset,
  });

  factory _FitRule.of(
    List<MeadowDockItem> items, {
    required double gap,
    required double inset,
  }) => _FitRule(
    formCounts: <int>[
      for (final MeadowDockItem item in items) item.forms.length,
    ],
    priorities: <int>[for (final MeadowDockItem item in items) item.priority],
    leaves: <bool>[for (final MeadowDockItem item in items) item.leaves],
    gap: gap,
    inset: inset,
  );

  final List<int> formCounts;
  final List<int> priorities;
  final List<bool> leaves;
  final double gap;
  final double inset;

  List<List<double>> _widthsByItem(List<double> probes) {
    int next = 0;
    return <List<double>>[
      for (final int count in formCounts)
        <double>[for (int form = 0; form < count; form++) probes[next++]],
    ];
  }

  double _used(MeadowDockFit fit, List<List<double>> widths) {
    double used = 0;
    int shown = 0;
    for (int item = 0; item < formCounts.length; item++) {
      final int? form = fit.formOf(item);
      if (form != null) {
        used += widths[item][form];
        shown++;
      }
    }
    return used + gap * math.max(0, shown - 1);
  }

  int? _nextToGiveWay(MeadowDockFit fit) {
    int? chosen;
    for (int item = 0; item < formCounts.length; item++) {
      final int? form = fit.formOf(item);
      final bool canStep =
          form != null && (form + 1 < formCounts[item] || leaves[item]);
      if (canStep &&
          (chosen == null || priorities[item] <= priorities[chosen])) {
        chosen = item;
      }
    }
    return chosen;
  }

  MeadowDockFit fitFor(List<double> probes, double room) {
    final List<List<double>> widths = _widthsByItem(probes);
    MeadowDockFit fit = MeadowDockFit.widest(formCounts.length);
    while (_used(fit, widths) > room + precisionErrorTolerance) {
      final int? item = _nextToGiveWay(fit);
      if (item == null) {
        return fit;
      }
      fit = fit._stepped(item, forms: formCounts[item]);
    }
    return fit;
  }

  @override
  bool operator ==(Object other) =>
      other is _FitRule &&
      listEquals(other.formCounts, formCounts) &&
      listEquals(other.priorities, priorities) &&
      listEquals(other.leaves, leaves) &&
      other.gap == gap &&
      other.inset == inset;

  @override
  int get hashCode => Object.hash(
    Object.hashAll(formCounts),
    Object.hashAll(priorities),
    Object.hashAll(leaves),
    gap,
    inset,
  );
}

typedef MeadowDockFitWidgetBuilder = Widget Function(
  BuildContext context,
  BoxConstraints constraints,
  MeadowDockFit fit,
);

class MeadowDockFitBuilder extends StatelessWidget {
  const MeadowDockFitBuilder({
    super.key,
    required this.items,
    required this.builder,
    this.gap = 0,
    this.inset = 0,
  });

  final List<MeadowDockItem> items;
  final MeadowDockFitWidgetBuilder builder;
  final double gap;
  final double inset;

  @override
  Widget build(BuildContext context) {
    return _FitHost(
      rule: _FitRule.of(items, gap: gap, inset: inset),
      children: <Widget>[
        _Probes(
          children: <Widget>[
            for (final MeadowDockItem item in items)
              for (final Widget form in item.forms)
                ExcludeFocus(child: TickerMode(enabled: false, child: form)),
          ],
        ),
        _FitLayoutBuilder(build: builder),
      ],
    );
  }
}

class _FitHost extends MultiChildRenderObjectWidget {
  const _FitHost({required this.rule, required super.children});

  final _FitRule rule;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderFitHost(rule);

  @override
  void updateRenderObject(BuildContext context, _RenderFitHost renderObject) {
    renderObject.rule = rule;
  }
}

class _FitHostParentData extends ContainerBoxParentData<RenderBox> {}

class _RenderFitHost extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _FitHostParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _FitHostParentData> {
  _RenderFitHost(this._rule);

  _FitRule _rule;

  set rule(_FitRule value) {
    if (value == _rule) {
      return;
    }
    _rule = value;
    markNeedsLayout();
  }

  _RenderProbes get _probes => firstChild! as _RenderProbes;

  _RenderFitLayoutBuilder get _built => lastChild! as _RenderFitLayoutBuilder;

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _FitHostParentData) {
      child.parentData = _FitHostParentData();
    }
  }

  @override
  void performLayout() {
    final BoxConstraints constraints = this.constraints;
    _probes.layout(
      BoxConstraints(maxHeight: constraints.maxHeight),
      parentUsesSize: true,
    );
    final MeadowDockFit fit = _rule.fitFor(
      _probes.widths,
      math.max(0, constraints.maxWidth - _rule.inset),
    );
    invokeLayoutCallback<BoxConstraints>((BoxConstraints _) {
      _built.fit = fit;
    });
    _built.layout(constraints, parentUsesSize: true);
    size = constraints.constrain(_built.size);
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    assert(
      debugCannotComputeDryLayout(
        reason: 'The dock fit builds its child during layout.',
      ),
    );
    return Size.zero;
  }

  @override
  double computeMinIntrinsicWidth(double height) => 0;

  @override
  double computeMaxIntrinsicWidth(double height) => 0;

  @override
  double computeMinIntrinsicHeight(double width) => 0;

  @override
  double computeMaxIntrinsicHeight(double width) => 0;

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      _built.hitTest(result, position: position);

  @override
  void paint(PaintingContext context, Offset offset) {
    context.paintChild(_built, offset);
  }

  @override
  bool paintsChild(RenderBox child) => identical(child, _built);

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {
    visitor(_built);
  }
}

class _Probes extends MultiChildRenderObjectWidget {
  const _Probes({required super.children});

  @override
  MultiChildRenderObjectElement createElement() => _ProbesElement(this);

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderProbes();
}

class _ProbesElement extends MultiChildRenderObjectElement {
  _ProbesElement(_Probes super.widget);

  @override
  void debugVisitOnstageChildren(ElementVisitor visitor) {}
}

class _ProbeParentData extends ContainerBoxParentData<RenderBox> {}

class _RenderProbes extends RenderBox
    with ContainerRenderObjectMixin<RenderBox, _ProbeParentData> {
  List<double> _widths = const <double>[];

  List<double> get widths => _widths;

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _ProbeParentData) {
      child.parentData = _ProbeParentData();
    }
  }

  @override
  void performLayout() {
    final BoxConstraints natural = BoxConstraints(
      maxHeight: constraints.maxHeight,
    );
    _widths = List<double>.unmodifiable(<double>[
      for (
        RenderBox? child = firstChild;
        child != null;
        child = childAfter(child)
      )
        (child..layout(natural, parentUsesSize: true)).size.width,
    ]);
    size = constraints.smallest;
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.smallest;

  @override
  void paint(PaintingContext context, Offset offset) {}

  @override
  bool paintsChild(RenderBox child) => false;

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {}
}

@immutable
class _FitInfo {
  const _FitInfo(this.constraints, this.fit);

  final BoxConstraints constraints;
  final MeadowDockFit fit;

  @override
  bool operator ==(Object other) =>
      other is _FitInfo && other.constraints == constraints && other.fit == fit;

  @override
  int get hashCode => Object.hash(constraints, fit);
}

class _FitLayoutBuilder extends AbstractLayoutBuilder<_FitInfo> {
  const _FitLayoutBuilder({required this.build});

  final MeadowDockFitWidgetBuilder build;

  @override
  Widget Function(BuildContext context, _FitInfo layoutInfo) get builder =>
      (BuildContext context, _FitInfo info) =>
          build(context, info.constraints, info.fit);

  @override
  RenderAbstractLayoutBuilderMixin<_FitInfo, RenderBox> createRenderObject(
    BuildContext context,
  ) => _RenderFitLayoutBuilder();
}

class _RenderFitLayoutBuilder extends RenderBox
    with
        RenderObjectWithChildMixin<RenderBox>,
        RenderObjectWithLayoutCallbackMixin,
        RenderAbstractLayoutBuilderMixin<_FitInfo, RenderBox> {
  MeadowDockFit? _fit;

  set fit(MeadowDockFit value) {
    if (value == _fit) {
      return;
    }
    _fit = value;
    markNeedsLayout();
  }

  @override
  _FitInfo get layoutInfo => _FitInfo(constraints, _fit!);

  @override
  void performLayout() {
    runLayoutCallback();
    final RenderBox? child = this.child;
    if (child == null) {
      size = constraints.smallest;
      return;
    }
    child.layout(constraints, parentUsesSize: true);
    size = constraints.constrain(child.size);
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    assert(
      debugCannotComputeDryLayout(
        reason: 'The dock fit builds its child during layout.',
      ),
    );
    return Size.zero;
  }

  @override
  double computeMinIntrinsicWidth(double height) => 0;

  @override
  double computeMaxIntrinsicWidth(double height) => 0;

  @override
  double computeMinIntrinsicHeight(double width) => 0;

  @override
  double computeMaxIntrinsicHeight(double width) => 0;

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) =>
      child?.getDistanceToActualBaseline(baseline) ??
      super.computeDistanceToActualBaseline(baseline);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      child?.hitTest(result, position: position) ?? false;

  @override
  void paint(PaintingContext context, Offset offset) {
    final RenderBox? child = this.child;
    if (child != null) {
      context.paintChild(child, offset);
    }
  }
}
