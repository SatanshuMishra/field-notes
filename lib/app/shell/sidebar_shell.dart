import 'dart:async';
import 'dart:math' as math;

import 'package:field_notes/design/focus/focus_ring.dart';
import 'package:field_notes/design/interaction/hover_fill.dart';
import 'package:field_notes/design/interaction/hover_style.dart';
import 'package:field_notes/design/interaction/min_target.dart';
import 'package:field_notes/design/interaction/pressable.dart';
import 'package:field_notes/design/keyboard/shortcut_modifier.dart';
import 'package:field_notes/features/streak/streak.dart';
import 'package:field_notes/features/updates/update_wording.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../design/flowers/flowers.dart';
import '../../design/icons/nav_icons.dart';
import '../../design/tokens/tokens.dart';
import '../../design/widgets/icon_sticker_button.dart';
import '../../design/widgets/widgets.dart';
import '../../domain/mood/flower_kind.dart';
import 'keep_focus_in_view.dart';
import 'shell_destination.dart';
import 'window_chrome.dart';

const double shellSidebarOpenWidth = 176;
const double shellSidebarCollapsedWidth = 68;
const double shellSidebarOpenMinWindowWidth = 860;
const Duration shellSidebarResize = Duration(milliseconds: 250);
const Cubic shellSidebarCurve = Cubic(0.2, 0.8, 0.2, 1);

String sidebarCollapseLabel(TargetPlatform platform) =>
    'Collapse sidebar (${primaryModifierLabel(platform)}\\)';

String sidebarExpandLabel(TargetPlatform platform) =>
    'Expand sidebar (${primaryModifierLabel(platform)}\\)';

const Key sidebarRailKey = ValueKey<String>('sidebar-rail');
const Key sidebarToggleKey = ValueKey<String>('sidebar-toggle');

const double _railPaddingVertical = 18;
const double _railPaddingHorizontal = 12;
const double _headHeight = 34;
const double _headGap = 20;
const double _headFlower = 30;
const double _headWordmarkGap = 8;
const double _headWordmarkInset = 4;
const double _headWordmarkSize = 22;
const double _navItemHeight = 40;
const double _navItemGap = 6;
const double _navItemPaddingVertical = 4;
const double _navIconSize = 18;
const double _navLabelGap = 10;
const double _boxGap = 10;
const double _footerGap = 8;
const double _updateNoticeGap = 8;
const double _settingsBadgeSize = 10;
const double _settingsBadgeBorder = 2;
const double _settingsBadgeOffset = -4;

const double _toggleExtent = 26;
const double _toggleTargetMac = 28;
const double _toggleTargetWindows = 40;
const double _toggleTop = 22;
const double _toggleOpenInset = 10;
const double _toggleOverhang = 13;
const double _toggleIconExtent = 16;
const double _toggleIconStroke = 2.2;
const double _toggleEdgeWidth = 1;

const BorderRadius _navItemRadius = BorderRadius.all(
  Radius.circular(Shapes.radiusControl),
);
const BorderRadius _toggleRadius = BorderRadius.all(
  Radius.circular(_toggleExtent / 2),
);

const String _soundOnLabel = 'Sound effects on';
const String _soundOffLabel = 'Sound effects off';

typedef SidebarSyncStatusBuilder = Widget Function(
  BuildContext context,
  bool collapsed,
);

const Key sidebarSyncStatusKey = ValueKey<String>('sidebar-sync-status');
const Key sidebarSyncDotKey = ValueKey<String>('sidebar-sync-dot');
const Key sidebarSyncSpinnerKey = ValueKey<String>('sidebar-sync-spinner');
const Key settingsBadgeKey = ValueKey<String>('settings-badge');

const double sidebarRailBoxExtent = 44;
const double sidebarSyncBoxMinHeight = 40;

const double _railGlyphExtent = 18;
const double _syncBoxPadding = 10;
const double _syncMarkSlot = 12;
const double _syncMarkGap = 7;
const double _syncDotSize = 8;
const double _syncSpinnerStroke = 1.8;
const double _windowTitleMaxTextScale = 1.5;

const BorderRadius _syncBoxRadius = BorderRadius.all(
  Radius.circular(Shapes.radiusIconButton),
);

double sidebarOpenWidth(TextScaler scaler) =>
    scaler.scale(shellSidebarOpenWidth);

bool windowForcesSidebarRail(double windowWidth) =>
    windowWidth < shellSidebarOpenMinWindowWidth;

double _toggleTarget(TargetPlatform platform) =>
    platform == TargetPlatform.windows
    ? _toggleTargetWindows
    : _toggleTargetMac;

double _toggleLeft({
  required bool collapsed,
  required double openWidth,
  required double target,
}) =>
    (collapsed
        ? shellSidebarCollapsedWidth + _toggleOverhang - _toggleExtent
        : openWidth - _toggleOpenInset - _toggleExtent) -
    (target - _toggleExtent) / 2;

String settingsSemanticLabel({required bool badged}) => badged
    ? '${ShellDestination.settings.label}$gearBadgeSuffix'
    : ShellDestination.settings.label;

bool meadowTabBadged(ShellDestination destination, int? meadowNeedsPick) =>
    destination == ShellDestination.garden && meadowNeedsPick != null;

String shellTabLabel(ShellDestination destination, {int? meadowNeedsPick}) =>
    meadowTabBadged(destination, meadowNeedsPick)
    ? '${destination.label}, $meadowNeedsPick needs a meadow'
    : destination.label;

class SettingsBadged extends StatelessWidget {
  const SettingsBadged({super.key, required this.badged, required this.child});

  final bool badged;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: <Widget>[
        child,
        if (badged)
          Positioned(
            top: _settingsBadgeOffset,
            right: _settingsBadgeOffset,
            child: IgnorePointer(
              child: ExcludeSemantics(
                child: Container(
                  key: settingsBadgeKey,
                  width: _settingsBadgeSize,
                  height: _settingsBadgeSize,
                  decoration: BoxDecoration(
                    color: Palette.coral,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: context.colors.page,
                      width: _settingsBadgeBorder,
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class SidebarShell extends StatefulWidget {
  const SidebarShell({
    super.key,
    required this.destinations,
    required this.selected,
    required this.onSelect,
    required this.onSound,
    required this.body,
    this.streak,
    this.syncStatus,
    this.updateNotice,
    this.settingsBadge = false,
    this.meadowNeedsPick,
    this.soundOn = true,
    this.obscured = false,
    this.collapsed = false,
    this.railOnly = false,
    this.onCollapsedChanged,
  });

  final List<ShellDestination> destinations;
  final ShellDestination selected;
  final ValueChanged<ShellDestination> onSelect;
  final VoidCallback onSound;
  final Widget body;
  final Widget? streak;
  final SidebarSyncStatusBuilder? syncStatus;
  final Widget Function(BuildContext context, bool collapsed)? updateNotice;
  final bool settingsBadge;
  final int? meadowNeedsPick;
  final bool soundOn;
  final bool obscured;
  final bool collapsed;
  final bool railOnly;
  final ValueChanged<bool>? onCollapsedChanged;

  @override
  State<SidebarShell> createState() => _SidebarShellState();
}

class _SidebarShellState extends State<SidebarShell> {
  final FocusNode _keys = FocusNode(
    debugLabel: 'sidebar-shortcuts',
    skipTraversal: true,
  );

  late final Map<Type, Action<Intent>> _actions = <Type, Action<Intent>>{
    _ToggleSidebarIntent: CallbackAction<_ToggleSidebarIntent>(
      onInvoke: (_ToggleSidebarIntent _) {
        _toggle();
        return null;
      },
    ),
  };

  bool get _toggles => widget.onCollapsedChanged != null;

  bool get _collapsed => widget.collapsed || widget.railOnly;

  @override
  void initState() {
    super.initState();
    FocusManager.instance.addListener(_onFocusChanged);
    WidgetsBinding.instance.addPostFrameCallback((Duration _) => _reclaim());
  }

  @override
  void didUpdateWidget(SidebarShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.obscured && !widget.obscured) {
      WidgetsBinding.instance.addPostFrameCallback((Duration _) => _reclaim());
    }
  }

  @override
  void dispose() {
    FocusManager.instance.removeListener(_onFocusChanged);
    _keys.dispose();
    super.dispose();
  }

  bool get _focusFellToScope {
    final FocusNode? focused = FocusManager.instance.primaryFocus;
    return focused == null || identical(focused, _keys.enclosingScope);
  }

  bool get _mayReclaim =>
      mounted && _toggles && !widget.obscured && _focusFellToScope;

  void _reclaim() {
    if (_mayReclaim) {
      _keys.requestFocus();
    }
  }

  void _onFocusChanged() {
    if (_mayReclaim) {
      scheduleMicrotask(_reclaim);
    }
  }

  void _toggle() {
    if (!widget.railOnly) {
      widget.onCollapsedChanged?.call(!widget.collapsed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final FieldNotesColors colors = context.colors;
    final bool obscured = widget.obscured;
    final Widget shell = KeepFocusInView(
      child: Scaffold(
        backgroundColor: colors.panelTop,
        body: Column(
          children: <Widget>[
            _dragBar(context),
            Expanded(
              child: ExcludeSemantics(
                excluding: obscured,
                child: ExcludeFocus(
                  excluding: obscured,
                  child: AbsorbPointer(
                    absorbing: obscured,
                    child: DecoratedBox(
                      decoration: _panelWash(colors),
                      child: DecoratedBox(
                        decoration: _panelGlow,
                        child: _panel(context),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
    if (!_toggles) {
      return shell;
    }
    return Shortcuts(
      includeSemantics: false,
      shortcuts: <ShortcutActivator, Intent>{
        primaryShortcut(
          LogicalKeyboardKey.backslash,
          Theme.of(context).platform,
        ): const _ToggleSidebarIntent(),
      },
      child: Actions(
        actions: _actions,
        child: Focus(focusNode: _keys, includeSemantics: false, child: shell),
      ),
    );
  }

  Widget _panel(BuildContext context) {
    final bool collapsed = _collapsed;
    final double openWidth = sidebarOpenWidth(MediaQuery.textScalerOf(context));
    final double target = _toggleTarget(Theme.of(context).platform);
    return FocusTraversalGroup(
      policy: OrderedTraversalPolicy(),
      child: Stack(
        clipBehavior: Clip.none,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              FocusTraversalOrder(
                order: const NumericFocusOrder(0),
                child: FocusTraversalGroup(child: _rail(context)),
              ),
              DashedDivider(
                axis: Axis.vertical,
                thickness: 1.0,
                color: context.colors.ink22,
              ),
              Expanded(
                child: FocusTraversalOrder(
                  order: const NumericFocusOrder(2),
                  child: FocusTraversalGroup(child: widget.body),
                ),
              ),
            ],
          ),
          if (_toggles && !widget.railOnly)
            AnimatedPositioned(
              duration: shellSidebarResize,
              curve: shellSidebarCurve,
              top: _toggleTop - (target - _toggleExtent) / 2,
              left: _toggleLeft(
                collapsed: collapsed,
                openWidth: openWidth,
                target: target,
              ),
              width: target,
              height: target,
              child: FocusTraversalOrder(
                order: const NumericFocusOrder(1),
                child: _SidebarToggle(collapsed: collapsed, onPressed: _toggle),
              ),
            ),
        ],
      ),
    );
  }

  Widget _dragBar(BuildContext context) {
    final FieldNotesColors colors = context.colors;
    final double slot = windowButtonsSlotWidthFor(Theme.of(context).platform);
    return WindowDragBand(
      key: windowTitleBarKey,
      child: Container(
        height: shellTitleBarHeight,
        padding: const EdgeInsets.symmetric(horizontal: shellTitleBarPadding),
        decoration: BoxDecoration(
          color: colors.titleBar,
          border: Border(bottom: BorderSide(color: colors.ink16, width: 1)),
        ),
        child: Row(
          children: <Widget>[
            SizedBox(
              key: const ValueKey<String>('traffic-lights'),
              width: slot,
            ),
            Expanded(
              child: Text(
                'field notes — a journal of days',
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textScaler: MediaQuery.textScalerOf(context)
                    .clamp(maxScaleFactor: _windowTitleMaxTextScale),
                style: context.textStyles.windowTitleAccent,
              ),
            ),
            SizedBox(width: slot),
          ],
        ),
      ),
    );
  }

  Widget _rail(BuildContext context) {
    final bool collapsed = _collapsed;
    final double width = collapsed
        ? shellSidebarCollapsedWidth
        : sidebarOpenWidth(MediaQuery.textScalerOf(context));
    return AnimatedContainer(
      key: sidebarRailKey,
      duration: shellSidebarResize,
      curve: shellSidebarCurve,
      width: width,
      child: ClipRect(
        child: OverflowBox(
          alignment: AlignmentDirectional.topStart,
          minWidth: width,
          maxWidth: width,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              vertical: _railPaddingVertical,
              horizontal: _railPaddingHorizontal,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                _head(context),
                const SizedBox(height: _headGap),
                for (final (int index, ShellDestination d)
                    in widget.destinations.indexed) ...<Widget>[
                  if (index > 0) const SizedBox(height: _navItemGap),
                  _railItem(context, d),
                ],
                const Spacer(),
                if (widget.updateNotice
                    case final Widget Function(BuildContext, bool)
                        notice) ...<Widget>[
                  notice(context, collapsed),
                  SizedBox(height: collapsed ? _boxGap : _updateNoticeGap),
                ],
                widget.streak ??
                    StreakPill(
                      form: collapsed
                          ? StreakPillForm.rail
                          : StreakPillForm.sidebar,
                    ),
                ?widget.syncStatus?.call(context, collapsed),
                SizedBox(
                  height: math.max(0, _boxGap - _footerFaceInset(context)),
                ),
                _footer(context),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _head(BuildContext context) {
    final bool collapsed = _collapsed;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: _headHeight),
      child: Padding(
        padding: EdgeInsets.only(left: collapsed ? 0 : _headWordmarkInset),
        child: Row(
          mainAxisAlignment: collapsed
              ? MainAxisAlignment.center
              : MainAxisAlignment.start,
          children: <Widget>[
            const FlowerBloom(kind: FlowerKind.peony, size: _headFlower),
            if (!collapsed) ...<Widget>[
              const SizedBox(width: _headWordmarkGap),
              Expanded(
                child: Text(
                  'field\nnotes',
                  overflow: TextOverflow.visible,
                  style: context.textStyles.wordmarkAccent.copyWith(
                    fontSize: _headWordmarkSize,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  double get _footerExtent =>
      _collapsed ? sidebarRailBoxExtent : iconStickerButtonExtent;

  double _footerFaceInset(BuildContext context) {
    final double extent = _footerExtent;
    final double target = math.max(
      minIconTargetOn(Theme.of(context).platform),
      extent,
    );
    return (target - extent) / 2;
  }

  Widget _footer(BuildContext context) {
    final FieldNotesColors colors = context.colors;
    final bool settingsSelected = widget.selected == ShellDestination.settings;
    final bool soundOn = widget.soundOn;
    final bool collapsed = _collapsed;
    final double extent = _footerExtent;
    final double glyphExtent = collapsed
        ? _railGlyphExtent
        : iconStickerGlyphExtent;
    final List<Widget> buttons = <Widget>[
      SettingsBadged(
        badged: widget.settingsBadge,
        child: IconStickerButton(
          key: const ValueKey<String>('settings-button'),
          glyph: IconStickerGlyph.gear,
          glyphColor: settingsSelected ? Palette.onAccent : colors.ink,
          background: settingsSelected ? Palette.coral : colors.cardLight,
          semanticLabel: settingsSemanticLabel(badged: widget.settingsBadge),
          selected: settingsSelected,
          onPressed: () => widget.onSelect(ShellDestination.settings),
          extent: extent,
          glyphExtent: glyphExtent,
        ),
      ),
      IconStickerButton(
        key: const ValueKey<String>('sound-button'),
        glyph: soundOn ? IconStickerGlyph.soundOn : IconStickerGlyph.soundOff,
        glyphColor: colors.ink,
        background: soundOn ? colors.cardLight : colors.cardWarm,
        semanticLabel: soundOn ? _soundOnLabel : _soundOffLabel,
        onPressed: widget.onSound,
        extent: extent,
        glyphExtent: glyphExtent,
      ),
    ];
    if (collapsed) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          buttons.first,
          SizedBox(
            height: math.max(0, _boxGap - 2 * _footerFaceInset(context)),
          ),
          buttons.last,
        ],
      );
    }
    return Row(
      children: <Widget>[
        buttons.first,
        const SizedBox(width: _footerGap),
        buttons.last,
      ],
    );
  }

  Widget _railItem(BuildContext context, ShellDestination d) {
    final FieldNotesShadows shadows = context.shadows;
    final bool collapsed = _collapsed;
    final bool isSelected = d == widget.selected;
    final Color foreground = isSelected
        ? Palette.onAccent
        : context.colors.inkSoft;
    final NavGlyph? glyph = d.glyph;
    final Widget item = Pressable(
      key: ValueKey<String>('rail-${d.name}'),
      label: shellTabLabel(d, meadowNeedsPick: widget.meadowNeedsPick),
      selected: isSelected,
      onPressed: () => widget.onSelect(d),
      borderRadius: _navItemRadius,
      paintsHover: false,
      builder: (BuildContext context, bool hovered) => ConstrainedBox(
        constraints: const BoxConstraints(minHeight: _navItemHeight),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: isSelected ? Palette.coral : null,
            border: isSelected ? shadows.outline : null,
            borderRadius: _navItemRadius,
            boxShadow: isSelected ? shadows.emphasis : null,
          ),
          child: HoverFill(
            hovered: hovered,
            surface: isSelected
                ? FocusRingSurface.dark
                : FocusRingSurface.light,
            borderRadius: _navItemRadius,
            position: DecorationPosition.background,
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: collapsed ? 0 : _railPaddingHorizontal,
                vertical: _navItemPaddingVertical,
              ),
              child: Row(
                mainAxisAlignment: collapsed
                    ? MainAxisAlignment.center
                    : MainAxisAlignment.start,
                children: <Widget>[
                  SettingsBadged(
                    badged: meadowTabBadged(d, widget.meadowNeedsPick),
                    child: glyph == null
                        ? Icon(d.icon, size: _navIconSize, color: foreground)
                        : NavIcon(
                            glyph: glyph,
                            color: foreground,
                            size: _navIconSize,
                          ),
                  ),
                  if (!collapsed) ...<Widget>[
                    const SizedBox(width: _navLabelGap),
                    Flexible(
                      child: Text(
                        d.label,
                        style: context.textStyles.navLabelSans.copyWith(
                          color: foreground,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
    if (!collapsed) {
      return item;
    }
    return Tooltip(message: d.label, excludeFromSemantics: true, child: item);
  }
}

class _ToggleSidebarIntent extends Intent {
  const _ToggleSidebarIntent();
}

class _SidebarToggle extends StatelessWidget {
  const _SidebarToggle({required this.collapsed, required this.onPressed});

  final bool collapsed;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final FieldNotesColors colors = context.colors;
    final TargetPlatform platform = Theme.of(context).platform;
    final String label = collapsed
        ? sidebarExpandLabel(platform)
        : sidebarCollapseLabel(platform);
    return Tooltip(
      message: label,
      excludeFromSemantics: true,
      child: Pressable(
        key: sidebarToggleKey,
        label: label,
        onPressed: onPressed,
        borderRadius: _toggleRadius,
        paintsHover: false,
        shape: HoverShape.circle,
        builder: (BuildContext context, bool hovered) => Center(
          child: SizedBox.square(
            dimension: _toggleExtent,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: hovered
                    ? colors.ink08
                    : collapsed
                    ? colors.cardWarm
                    : Colors.transparent,
                shape: BoxShape.circle,
                border: Border.all(
                  color: collapsed ? colors.ink25 : Colors.transparent,
                  width: _toggleEdgeWidth,
                ),
              ),
              child: Center(
                child: CustomPaint(
                  size: const Size.square(_toggleIconExtent),
                  painter: SidebarChevronPainter(
                    pointsBack: !collapsed,
                    color: colors.mutedDeep,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class SidebarChevronPainter extends CustomPainter {
  const SidebarChevronPainter({required this.pointsBack, required this.color});

  final bool pointsBack;
  final Color color;

  static const double viewBox = 24;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.shortestSide / viewBox);
    final Path chevron = pointsBack
        ? (Path()
            ..moveTo(15, 5)
            ..lineTo(8, 12)
            ..lineTo(15, 19))
        : (Path()
            ..moveTo(9, 5)
            ..lineTo(16, 12)
            ..lineTo(9, 19));
    canvas.drawPath(
      chevron,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = _toggleIconStroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..isAntiAlias = true,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(SidebarChevronPainter oldDelegate) =>
      oldDelegate.pointsBack != pointsBack || oldDelegate.color != color;
}

const double _panelGlowBaseRadius = 0.5;
const double _panelGlowExtentX = 1.2;
const double _panelGlowExtentY = 0.6;
const double _panelGlowCentreX = 0.15;
const double _panelGlowFadeStop = 0.55;

const Color _panelCoralTintFade = Color(0x00B8566A);

BoxDecoration _panelWash(FieldNotesColors colors) => BoxDecoration(
  gradient: LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: <Color>[colors.panelTop, colors.panelBottom],
  ),
);

const BoxDecoration _panelGlow = BoxDecoration(
  gradient: RadialGradient(
    center: Alignment(2 * _panelGlowCentreX - 1, -1),
    radius: _panelGlowBaseRadius,
    colors: <Color>[Palette.panelCoralTint, _panelCoralTintFade],
    stops: <double>[0, _panelGlowFadeStop],
    transform: _PanelGlowScale(),
  ),
);

class _PanelGlowScale extends GradientTransform {
  const _PanelGlowScale();

  @override
  Matrix4 transform(Rect bounds, {TextDirection? textDirection}) {
    final double base = _panelGlowBaseRadius * bounds.shortestSide;
    if (base <= 0) {
      return Matrix4.identity();
    }
    final double scaleX = _panelGlowExtentX * bounds.width / base;
    final double scaleY = _panelGlowExtentY * bounds.height / base;
    final double centreX = bounds.left + _panelGlowCentreX * bounds.width;
    final double centreY = bounds.top;
    return Matrix4.identity()
      ..setEntry(0, 0, scaleX)
      ..setEntry(1, 1, scaleY)
      ..setEntry(0, 3, centreX * (1 - scaleX))
      ..setEntry(1, 3, centreY * (1 - scaleY));
  }
}

class SidebarSyncBox extends StatelessWidget {
  const SidebarSyncBox({
    super.key,
    required this.headline,
    required this.tone,
    required this.collapsed,
    required this.onPressed,
    this.detail,
    this.busy = false,
  });

  final String headline;
  final String? detail;
  final Color tone;
  final bool busy;
  final bool collapsed;
  final VoidCallback onPressed;

  String get words => switch (detail) {
    final String detail => '$headline · $detail',
    null => headline,
  };

  @override
  Widget build(BuildContext context) {
    final FieldNotesColors colors = context.colors;
    return Padding(
      padding: const EdgeInsets.only(top: _boxGap),
      child: Pressable(
        key: sidebarSyncStatusKey,
        label: words,
        iconOnly: collapsed,
        onPressed: onPressed,
        borderRadius: _syncBoxRadius,
        paintsHover: false,
        builder: (BuildContext context, bool hovered) => DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(
            border: context.shadows.outline,
            borderRadius: _syncBoxRadius,
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: colors.cardLight,
              borderRadius: _syncBoxRadius,
            ),
            child: HoverFill(
              hovered: hovered,
              borderRadius: _syncBoxRadius,
              position: DecorationPosition.background,
              child: collapsed ? _railFace(context) : _openFace(context),
            ),
          ),
        ),
      ),
    );
  }

  Widget _railFace(BuildContext context) => SizedBox.square(
    dimension: sidebarRailBoxExtent,
    child: Center(child: _mark(context)),
  );

  Widget _openFace(BuildContext context) {
    final FieldNotesColors colors = context.colors;
    final TextStyle headlineStyle = context.textStyles.caption11Sans.copyWith(
      color: colors.ink,
    );
    final String? detail = this.detail;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: sidebarSyncBoxMinHeight),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: _syncBoxPadding),
        child: Row(
          children: <Widget>[
            _mark(context),
            const SizedBox(width: _syncMarkGap),
            Flexible(
              child: Text.rich(
                TextSpan(
                  children: <InlineSpan>[
                    TextSpan(text: headline, style: headlineStyle),
                    if (detail != null)
                      TextSpan(
                        text: ' · $detail',
                        style: headlineStyle.copyWith(
                          color: colors.muted,
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                  ],
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _mark(BuildContext context) => SizedBox.square(
    dimension: _syncMarkSlot,
    child: busy
        ? CircularProgressIndicator(
            key: sidebarSyncSpinnerKey,
            color: tone,
            backgroundColor: context.colors.ink16,
            strokeWidth: _syncSpinnerStroke,
          )
        : Center(
            child: DecoratedBox(
              key: sidebarSyncDotKey,
              decoration: BoxDecoration(color: tone, shape: BoxShape.circle),
              child: const SizedBox.square(dimension: _syncDotSize),
            ),
          ),
  );
}
