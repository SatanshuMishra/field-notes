import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

import 'package:field_notes/design/focus/focus_ring.dart';
import 'package:field_notes/design/keyboard/shortcut_modifier.dart';
import 'package:field_notes/design/tokens/tokens.dart';
import 'package:field_notes/design/widgets/note_column.dart';
import 'package:field_notes/domain/notes/markdown/markdown.dart';
import 'package:field_notes/features/note_engine/capabilities.dart';
import 'package:field_notes/features/note_engine/document/selection.dart';
import 'package:field_notes/features/note_engine/layout/block_layout.dart'
    show noteCheckboxTarget, noteTouchCheckboxTarget;
import 'package:field_notes/features/note_engine/layout/note_layout.dart'
    show PhotoRect;
import 'package:field_notes/features/note_engine/layout/note_layout_engine.dart';
import 'package:field_notes/features/note_engine/projection/atomic_objects.dart';
import 'package:field_notes/features/note_engine/projection/visible_text.dart';
import 'package:field_notes/features/note_engine/render/note_view.dart';
import 'package:field_notes/features/note_engine/render/render_note_view.dart';
import 'package:field_notes/features/notes/render/note_photo_block.dart'
    show NoteMediaScope;

const double _columnEms = 45;
const String _objectReplacement = '\uFFFC';

class NoteReaderView extends StatefulWidget {
  const NoteReaderView({
    super.key,
    required this.source,
    this.selectable = true,
    this.onToggleTask,
    this.onOpenPhoto,
  });

  final String source;
  final bool selectable;
  final ValueChanged<int>? onToggleTask;
  final ValueChanged<int>? onOpenPhoto;

  @override
  State<NoteReaderView> createState() => _NoteReaderViewState();
}

class _NoteReaderViewState extends State<NoteReaderView> {
  final NoteLayoutEngine _engine = NoteLayoutEngine();
  final GlobalKey _renderKey = GlobalKey();
  final GlobalKey _anchorKey = GlobalKey();
  final ContextMenuController _menu = ContextMenuController();
  final Object _tapGroup = Object();
  late MdTree _tree;
  late VisibleText _visible;
  late List<MdRange> _photoLines;
  FocusNode? _focusNode;
  NoteSelection? _selection;
  int _pressOffset = 0;
  bool _overTarget = false;
  bool _anchorSyncPending = false;
  List<(int, Rect)> _anchors = const <(int, Rect)>[];

  @override
  void initState() {
    super.initState();
    _project();
    _focusNode = widget.selectable
        ? FocusNode(debugLabel: 'NoteReaderView')
        : null;
  }

  @override
  void didUpdateWidget(NoteReaderView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.source != widget.source) {
      _project();
      _selection = null;
      _menu.remove();
    }
    if (oldWidget.selectable != widget.selectable) {
      _focusNode?.dispose();
      _focusNode = widget.selectable
          ? FocusNode(debugLabel: 'NoteReaderView')
          : null;
      _selection = null;
      _menu.remove();
    }
  }

  @override
  void dispose() {
    _menu.remove();
    _focusNode?.dispose();
    super.dispose();
  }

  void _project() {
    _tree = parseNoteTree(widget.source, tables: tablesEnabled);
    _visible = const NoteVisibleProjector().project(widget.source, _tree, null);
    _photoLines = List<MdRange>.unmodifiable(<MdRange>[
      for (final MdBlock block in _tree.blocks)
        if (block.photoLine != null) block.sourceRange,
    ]);
  }

  RenderNoteView? get _render {
    final RenderObject? object = _renderKey.currentContext?.findRenderObject();
    return object is RenderNoteView && object.attached ? object : null;
  }

  int? _offsetAt(Offset global) {
    final RenderNoteView? render = _render;
    if (render == null) {
      return null;
    }
    return render.noteLayout.positionAt(render.globalToContent(global)).offset;
  }

  void _select(NoteSelection? selection) {
    if (selection == _selection) {
      return;
    }
    setState(() {
      _selection = selection;
    });
  }

  int? _checkboxAt(Offset global, PointerDeviceKind kind) {
    final RenderNoteView? render = _render;
    if (render == null) {
      return null;
    }
    return render.checkboxAt(
      render.globalToLocal(global),
      target: kind == PointerDeviceKind.touch
          ? noteTouchCheckboxTarget
          : noteCheckboxTarget(defaultTargetPlatform),
    );
  }

  (double, double) _checkboxOverhang() =>
      _render?.checkboxOverhang(noteCheckboxTarget(defaultTargetPlatform)) ??
      (0, 0);

  bool _reachesCheckbox(Offset global) =>
      _checkboxAt(global, PointerDeviceKind.mouse) != null;

  void _scheduleAnchorSync() {
    if (_anchorSyncPending) {
      return;
    }
    _anchorSyncPending = true;
    WidgetsBinding.instance.addPostFrameCallback((Duration _) {
      _anchorSyncPending = false;
      if (mounted) {
        _syncAnchors();
      }
    });
  }

  void _syncAnchors() {
    final RenderNoteView? render = _render;
    final RenderObject? stack = _anchorKey.currentContext?.findRenderObject();
    if (render == null || !render.hasSize || stack is! RenderBox) {
      return;
    }
    final Offset origin = stack.globalToLocal(
      render.localToGlobal(Offset.zero),
    );
    final List<(int, Rect)> anchors = List<(int, Rect)>.unmodifiable(
      <(int, Rect)>[
        for (final (int boxStart, Rect area) in render.checkboxRows(
          noteCheckboxTarget(defaultTargetPlatform),
        ))
          (boxStart, area.shift(origin)),
      ],
    );
    if (!listEquals(anchors, _anchors)) {
      setState(() => _anchors = anchors);
    }
  }

  void _focusCheckbox(int boxStart, bool focused) {
    final RenderNoteView? render = _render;
    if (render == null) {
      return;
    }
    if (focused) {
      render.focusedCheckbox = boxStart;
    } else if (render.focusedCheckbox == boxStart) {
      render.focusedCheckbox = null;
    }
  }

  Widget _withAnchors(Widget view, ValueChanged<int> onToggleTask) {
    _scheduleAnchorSync();
    return _CheckboxInsets(
      overhang: _checkboxOverhang,
      reaches: _reachesCheckbox,
      child: Stack(
        key: _anchorKey,
        clipBehavior: Clip.none,
        children: <Widget>[
          view,
          for (final (int boxStart, Rect area) in _anchors)
            Positioned.fromRect(
              key: ValueKey<int>(boxStart),
              rect: area,
              child: IgnorePointer(
                child: Focus(
                  canRequestFocus: false,
                  skipTraversal: true,
                  includeSemantics: false,
                  onFocusChange: (bool focused) =>
                      _focusCheckbox(boxStart, focused),
                  child: FocusRing(
                    onPressed: () => onToggleTask(boxStart),
                    includeFocusSemantics: false,
                    borderRadius: Shapes.buttonBorderRadius,
                    child: const SizedBox.expand(),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  int? _photoAt(Offset global, PointerDeviceKind kind) {
    final RenderNoteView? render = _render;
    if (render == null ||
        (widget.onToggleTask != null && _checkboxAt(global, kind) != null)) {
      return null;
    }
    final Offset content = render.globalToContent(global);
    for (final PhotoRect photo in render.noteLayout.photoRects) {
      if (!photo.imageRect.contains(content)) {
        continue;
      }
      final int index = _photoLines.indexWhere(
        (MdRange line) => line.contains(photo.sourceRange.start),
      );
      return index < 0 ? null : index;
    }
    return null;
  }

  bool _targetAt(Offset global, PointerDeviceKind kind) =>
      (widget.onToggleTask != null && _checkboxAt(global, kind) != null) ||
      (widget.onOpenPhoto != null && _photoAt(global, kind) != null);

  void _setOverTarget(bool over) {
    if (over != _overTarget) {
      setState(() => _overTarget = over);
    }
  }

  void _handleHover(PointerHoverEvent event) {
    _setOverTarget(_targetAt(event.position, event.kind));
  }

  void _handleHoverExit(PointerExitEvent event) {
    _setOverTarget(false);
  }

  NoteSelection _wordAt(int offset) {
    final RenderNoteView? render = _render;
    if (render == null) {
      return NoteSelection.collapsed(offset);
    }
    final MdRange word = render.noteLayout.wordBoundary(offset);
    return NoteSelection(anchor: word.start, head: word.end);
  }

  NoteSelection _sourceLineAt(int offset) {
    final String source = widget.source;
    final int start = offset == 0
        ? 0
        : source.lastIndexOf('\n', offset - 1) + 1;
    final int breakAt = source.indexOf('\n', offset);
    final int lineEnd = breakAt < 0 ? source.length : breakAt;
    final int end = lineEnd > start && source.codeUnitAt(lineEnd - 1) == 0x0D
        ? lineEnd - 1
        : lineEnd;
    return NoteSelection(anchor: start, head: end);
  }

  void _handleTapDown(TapDragDownDetails details) {
    if (widget.onToggleTask != null &&
        _checkboxAt(details.globalPosition, PointerDeviceKind.mouse) != null) {
      return;
    }
    if (widget.onOpenPhoto != null &&
        _photoAt(details.globalPosition, PointerDeviceKind.mouse) != null) {
      return;
    }
    final int? offset = _offsetAt(details.globalPosition);
    _focusNode?.requestFocus();
    _menu.remove();
    if (offset == null) {
      return;
    }
    final NoteSelection? current = _selection;
    switch (details.consecutiveTapCount) {
      case 1:
        _pressOffset = offset;
        _select(
          HardwareKeyboard.instance.isShiftPressed && current != null
              ? NoteSelection(anchor: current.anchor, head: offset)
              : NoteSelection.collapsed(offset),
        );
      case 2:
        _select(_wordAt(_pressOffset));
      default:
        _select(_sourceLineAt(_pressOffset));
    }
  }

  void _handleDragUpdate(TapDragUpdateDetails details) {
    final NoteSelection? current = _selection;
    final int? offset = _offsetAt(details.globalPosition);
    if (current == null || offset == null) {
      return;
    }
    _select(NoteSelection(anchor: current.anchor, head: offset));
  }

  void _handleLongPressStart(LongPressStartDetails details) {
    final int? offset = _offsetAt(details.globalPosition);
    _focusNode?.requestFocus();
    if (offset == null) {
      return;
    }
    _pressOffset = offset;
    _select(_wordAt(offset));
    WidgetsBinding.instance
      ..addPostFrameCallback((Duration _) {
        if (mounted) {
          _showMenu();
        }
      })
      ..ensureVisualUpdate();
  }

  void _handleTapOutside(PointerDownEvent event) {
    _menu.remove();
    _select(null);
  }

  void _showMenu() {
    final RenderNoteView? render = _render;
    final NoteSelection? selection = _selection;
    if (render == null || selection == null) {
      return;
    }
    final Rect? local = render.contentRectToLocal(
      render.noteLayout.rangeBounds(MdRange(selection.start, selection.end)),
    );
    if (local == null) {
      return;
    }
    final TextSelectionToolbarAnchors anchors = TextSelectionToolbarAnchors(
      primaryAnchor: render.localToGlobal(local.topCenter),
      secondaryAnchor: render.localToGlobal(local.bottomCenter),
    );
    _menu.show(
      context: context,
      contextMenuBuilder: (BuildContext context) => TapRegion(
        groupId: _tapGroup,
        child: AdaptiveTextSelectionToolbar.buttonItems(
          anchors: anchors,
          buttonItems: <ContextMenuButtonItem>[
            ContextMenuButtonItem(
              type: ContextMenuButtonType.copy,
              onPressed: () {
                _copy();
                _menu.remove();
              },
            ),
            ContextMenuButtonItem(
              type: ContextMenuButtonType.selectAll,
              onPressed: () {
                _selectAll();
                _menu.remove();
              },
            ),
          ],
        ),
      ),
    );
  }

  String? get _selectedText {
    final NoteSelection? selection = _selection;
    if (selection == null || selection.isCollapsed) {
      return null;
    }
    final OffsetMap map = _visible.map;
    final int length = _visible.text.length;
    final int start = map.sourceToVisible(selection.start).clamp(0, length);
    final int end = map.sourceToVisible(selection.end).clamp(start, length);
    return _visible.text
        .substring(start, end)
        .replaceAll(_objectReplacement, '');
  }

  void _copy() {
    final String? text = _selectedText;
    if (text == null) {
      return;
    }
    Clipboard.setData(ClipboardData(text: text));
  }

  void _selectAll() {
    _select(NoteSelection(anchor: 0, head: widget.source.length));
  }

  Map<ShortcutActivator, Intent> get _shortcuts {
    return <ShortcutActivator, Intent>{
      primaryShortcut(LogicalKeyboardKey.keyC, defaultTargetPlatform):
          CopySelectionTextIntent.copy,
      primaryShortcut(LogicalKeyboardKey.keyA, defaultTargetPlatform):
          const SelectAllTextIntent(SelectionChangedCause.keyboard),
    };
  }

  Widget _view(BuildContext context) {
    final ValueChanged<int>? onToggleTask = widget.onToggleTask;
    final ValueChanged<int>? onOpenPhoto = widget.onOpenPhoto;
    final Widget view = _noteView(context);
    if (onToggleTask == null && onOpenPhoto == null) {
      return view;
    }
    return MouseRegion(
      hitTestBehavior: HitTestBehavior.deferToChild,
      cursor: _overTarget ? SystemMouseCursors.click : MouseCursor.defer,
      onHover: _handleHover,
      onExit: _handleHoverExit,
      child: RawGestureDetector(
        gestures: <Type, GestureRecognizerFactory>{
          if (onToggleTask != null)
            _CheckboxTapRecognizer:
                GestureRecognizerFactoryWithHandlers<_CheckboxTapRecognizer>(
                  () => _CheckboxTapRecognizer(
                    checkboxAt: _checkboxAt,
                    debugOwner: this,
                  ),
                  (_CheckboxTapRecognizer recognizer) {
                    recognizer
                      ..checkboxAt = _checkboxAt
                      ..onToggle = onToggleTask;
                  },
                ),
          if (onOpenPhoto != null)
            _PhotoTapRecognizer:
                GestureRecognizerFactoryWithHandlers<_PhotoTapRecognizer>(
                  () =>
                      _PhotoTapRecognizer(photoAt: _photoAt, debugOwner: this),
                  (_PhotoTapRecognizer recognizer) {
                    recognizer
                      ..photoAt = _photoAt
                      ..onOpen = onOpenPhoto;
                  },
                ),
        },
        child: onToggleTask == null ? view : _withAnchors(view, onToggleTask),
      ),
    );
  }

  Widget _noteView(BuildContext context) => NoteView(
    renderKey: _renderKey,
    source: widget.source,
    tree: _tree,
    visibleText: _visible,
    runLayout: _engine.layout,
    onFontsChanged: _engine.clearCache,
    mediaResolver: NoteMediaScope.maybeResolverOf(context),
    readOnly: true,
    selection: widget.selectable ? _selection : null,
    onToggleTask: widget.onToggleTask,
  );

  Widget _selectableView(BuildContext context) {
    final FocusNode? focusNode = _focusNode;
    if (focusNode == null) {
      return _view(context);
    }
    return TapRegion(
      groupId: _tapGroup,
      onTapOutside: _handleTapOutside,
      child: Shortcuts(
        shortcuts: _shortcuts,
        child: Actions(
          actions: <Type, Action<Intent>>{
            CopySelectionTextIntent: CallbackAction<CopySelectionTextIntent>(
              onInvoke: (CopySelectionTextIntent intent) {
                _copy();
                return null;
              },
            ),
            SelectAllTextIntent: CallbackAction<SelectAllTextIntent>(
              onInvoke: (SelectAllTextIntent intent) {
                _selectAll();
                return null;
              },
            ),
          },
          child: Focus(
            focusNode: focusNode,
            includeSemantics: false,
            child: RawGestureDetector(
              excludeFromSemantics: true,
              gestures: <Type, GestureRecognizerFactory>{
                TapAndPanGestureRecognizer:
                    GestureRecognizerFactoryWithHandlers<
                      TapAndPanGestureRecognizer
                    >(
                      () => TapAndPanGestureRecognizer(
                        debugOwner: this,
                        supportedDevices: const <PointerDeviceKind>{
                          PointerDeviceKind.mouse,
                        },
                      ),
                      (TapAndPanGestureRecognizer recognizer) {
                        recognizer
                          ..onTapDown = _handleTapDown
                          ..onDragUpdate = _handleDragUpdate;
                      },
                    ),
                LongPressGestureRecognizer:
                    GestureRecognizerFactoryWithHandlers<
                      LongPressGestureRecognizer
                    >(
                      () => LongPressGestureRecognizer(
                        debugOwner: this,
                        supportedDevices: const <PointerDeviceKind>{
                          PointerDeviceKind.touch,
                        },
                      ),
                      (LongPressGestureRecognizer recognizer) {
                        recognizer.onLongPressStart = _handleLongPressStart;
                      },
                    ),
              },
              child: _view(context),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool fillsWidth = NoteMeasureScope.fillsWidthOf(context);
    final double em = MediaQuery.textScalerOf(context).scale(16);
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double available = constraints.maxWidth;
        final double column = fillsWidth && constraints.hasBoundedWidth
            ? available
            : math.min(available, _columnEms * em);
        return Align(
          alignment: Alignment.topCenter,
          heightFactor: 1,
          child: SizedBox(
            width: column,
            child: widget.selectable
                ? _selectableView(context)
                : _view(context),
          ),
        );
      },
    );
  }
}

class _CheckboxInsets extends SingleChildRenderObjectWidget {
  const _CheckboxInsets({
    required this.overhang,
    required this.reaches,
    required super.child,
  });

  final (double, double) Function() overhang;
  final bool Function(Offset global) reaches;

  @override
  _RenderCheckboxInsets createRenderObject(BuildContext context) =>
      _RenderCheckboxInsets(overhang: overhang, reaches: reaches);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderCheckboxInsets renderObject,
  ) {
    renderObject
      ..overhang = overhang
      ..reaches = reaches;
  }
}

class _RenderCheckboxInsets extends RenderShiftedBox {
  _RenderCheckboxInsets({required this.overhang, required this.reaches})
    : super(null);

  (double, double) Function() overhang;
  bool Function(Offset global) reaches;

  @override
  void performLayout() {
    final RenderBox? child = this.child;
    if (child == null) {
      size = constraints.smallest;
      return;
    }
    child.layout(constraints.copyWith(minHeight: 0), parentUsesSize: true);
    final (double top, double bottom) = overhang();
    (child.parentData! as BoxParentData).offset = Offset(0, top);
    size = constraints.constrain(
      Size(child.size.width, child.size.height + top + bottom),
    );
  }

  @override
  bool hitTestSelf(Offset position) => reaches(localToGlobal(position));
}

class _CheckboxTapRecognizer extends TapGestureRecognizer {
  _CheckboxTapRecognizer({required this.checkboxAt, super.debugOwner}) {
    onTapDown = _handleDown;
    onTapCancel = _handleCancel;
    onTap = _handleTap;
  }

  int? Function(Offset global, PointerDeviceKind kind) checkboxAt;
  ValueChanged<int>? onToggle;
  int? _pressed;

  @override
  bool isPointerAllowed(PointerDownEvent event) =>
      super.isPointerAllowed(event) &&
      checkboxAt(event.position, event.kind) != null;

  void _handleDown(TapDownDetails details) {
    _pressed = checkboxAt(
      details.globalPosition,
      details.kind ?? PointerDeviceKind.touch,
    );
  }

  void _handleCancel() {
    _pressed = null;
  }

  void _handleTap() {
    final int? box = _pressed;
    _pressed = null;
    if (box != null) {
      onToggle?.call(box);
    }
  }
}

class _PhotoTapRecognizer extends TapGestureRecognizer {
  _PhotoTapRecognizer({required this.photoAt, super.debugOwner}) {
    onTapDown = _handleDown;
    onTapCancel = _handleCancel;
    onTap = _handleTap;
  }

  int? Function(Offset global, PointerDeviceKind kind) photoAt;
  ValueChanged<int>? onOpen;
  int? _pressed;

  @override
  bool isPointerAllowed(PointerDownEvent event) =>
      super.isPointerAllowed(event) &&
      photoAt(event.position, event.kind) != null;

  void _handleDown(TapDownDetails details) {
    _pressed = photoAt(
      details.globalPosition,
      details.kind ?? PointerDeviceKind.touch,
    );
  }

  void _handleCancel() {
    _pressed = null;
  }

  void _handleTap() {
    final int? photo = _pressed;
    _pressed = null;
    if (photo != null) {
      onOpen?.call(photo);
    }
  }
}
