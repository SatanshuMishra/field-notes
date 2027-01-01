import 'dart:math' as math;

import 'package:field_notes/app/shell/shell_layout.dart';
import 'package:field_notes/data/updates/bundled_changelog.dart';
import 'package:field_notes/data/updates/changelog_parser.dart';
import 'package:field_notes/design/feedback/dialog_host.dart';
import 'package:field_notes/design/focus/focus_ring.dart';
import 'package:field_notes/design/icons/settings_icons.dart';
import 'package:field_notes/design/interaction/hover_fill.dart';
import 'package:field_notes/design/interaction/hover_style.dart';
import 'package:field_notes/design/interaction/pressable.dart';
import 'package:field_notes/design/tokens/tokens.dart';
import 'package:field_notes/design/widgets/widgets.dart';
import 'package:field_notes/domain/updates/updates.dart';
import 'package:field_notes/features/updates/update_controller.dart';
import 'package:field_notes/features/updates/update_providers.dart';
import 'package:field_notes/features/updates/update_wording.dart';
import 'package:field_notes/state/installed_app_provider.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

const Key updateNotesPanelKey = ValueKey<String>('update-notes-panel');
const Key updateNotesSheetKey = ValueKey<String>('update-notes-sheet');
const Key updateNotesTileKey = ValueKey<String>('update-notes-tile');
const Key updateNotesNoteKey = ValueKey<String>('update-notes-note');
const Key updateNotesProgressKey = ValueKey<String>('update-notes-progress');
const Key updateNotesFooterKey = ValueKey<String>('update-notes-footer');
const Key updateNotesCloseKey = ValueKey<String>('update-notes-close');
const Key updateNotesActionKey = ValueKey<String>('update-notes-action');
const Key updateNotesLaterKey = ValueKey<String>('update-notes-later');

const double updateNotesPanelMaxWidth = 660;
const double updateNotesPanelSideRoom = 80;
const double updateNotesPanelHeightRoom = 64;
const double updateNotesDesktopTile = 48;
const double updateNotesPhoneTile = 44;
const double updateNotesCloseSize = 40;
const double updateNotesPhoneActionHeight = 52;
const double updateNotesPhoneSecondaryHeight = 48;
const double updateNotesProgressHeight = 10;

const double _scrimAlpha = 0.42;
const double _panelBorder = 2;
const double _panelRadius = 18;
const double _tileRadius = 12;
const double _tileFillAlpha = 0.10;
const double _tileBorderAlpha = 0.45;
const double _tileIcon = 22;
const double _tileGap = 16;
const double _desktopKicker = 16;
const double _phoneKicker = 15;
const double _desktopTitle = 26;
const double _phoneTitle = 22;
const double _titleHeight = 1.15;
const double _metaSize = 12;
const double _metaGap = 2;
const double _desktopIntroSize = 16;
const double _desktopIntroHeight = 1.6;
const double _phoneIntroSize = 15;
const double _phoneIntroHeight = 1.55;
const int _introCharacters = 60;
const double _groupTitleSize = 19;
const int _itemCharacters = 64;
const double _itemSize = 14;
const double _itemHeight = 1.55;
const double _itemDot = 6;
const double _itemDotGap = 10;
const double _itemGap = 6;
const double _groupGap = 16;
const double _groupTitleGap = 4;
const double _introGap = 18;
const double _footerRuleThickness = 1;
const double _footerNoteSize = 12.5;
const double _phoneNoteSize = 13;
const double _noteHeight = 1.35;
const double _noteIcon = 16;
const double _noteIconGap = 6;
const double _footerButtonGap = 12;
const double _phoneButtonRadius = 14;
const double _phoneButtonLabel = 15;
const double _desktopActionRadius = 12;
const double _desktopActionLabel = 14;
const double _desktopActionHeight = 40;
const double _desktopActionMinWidth = 212;
const double _spinnerSize = 15;
const double _spinnerStroke = 2.2;
const double _spinnerStillValue = 0.3;
const double _spinnerTrackAlpha = 0.28;
const double _spinnerGap = 9;
const double _closeIcon = 18;
const Duration _fillGlide = Duration(milliseconds: 240);

const EdgeInsets _desktopHeaderPadding = EdgeInsets.fromLTRB(28, 24, 20, 14);
const EdgeInsets _desktopRulePadding = EdgeInsets.symmetric(horizontal: 28);
const EdgeInsets _desktopNotesPadding = EdgeInsets.fromLTRB(28, 20, 28, 24);
const EdgeInsets _desktopFooterPadding = EdgeInsets.fromLTRB(28, 14, 24, 16);
const EdgeInsets _phoneHeaderPadding = EdgeInsets.fromLTRB(20, 10, 20, 12);
const EdgeInsets _phoneRulePadding = EdgeInsets.symmetric(horizontal: 20);
const EdgeInsets _phoneNotesPadding = EdgeInsets.fromLTRB(20, 16, 20, 16);
const EdgeInsets _phoneNotePadding = EdgeInsets.fromLTRB(20, 10, 20, 0);
const EdgeInsets _phoneFooterPadding = EdgeInsets.fromLTRB(12, 10, 12, 12);
const EdgeInsets _actionPadding = EdgeInsets.symmetric(
  horizontal: 16,
  vertical: 8,
);
const EdgeInsets _laterPadding = EdgeInsets.symmetric(
  horizontal: 13,
  vertical: 10,
);

ReleaseInfo? _releaseOf(UpdateStatus status) => switch (status) {
  UpdateAvailable(:final ReleaseInfo release) => release,
  UpdateDownloading(:final ReleaseInfo release) => release,
  UpdateRestarting(:final ReleaseInfo release) => release,
  UpdateIdle() ||
  UpdateChecking() ||
  UpdateCurrent() ||
  UpdateCheckFailed() => null,
};

int? _downloadSize(
  WidgetRef ref,
  ReleaseInfo release,
  TargetPlatform platform,
) {
  final String? name = platformAssetName(
    platform,
    release,
    windowsOnArm: ref.watch(windowsOnArmProvider),
  );
  return name == null ? null : release.asset(name)?.size;
}

double _characters(BuildContext context, TextStyle style, int count) {
  final TextPainter painter = TextPainter(
    text: TextSpan(
      text: '0',
      style: DefaultTextStyle.of(context).style.merge(style),
    ),
    textScaler: MediaQuery.textScalerOf(context),
    textDirection: Directionality.of(context),
  )..layout();
  final double width = painter.width * count;
  painter.dispose();
  return width;
}

Future<void> showUpdateNotes(
  BuildContext context,
  WidgetRef ref, {
  required bool newVersion,
}) async {
  final ReleaseInfo? release = _releaseOf(ref.read(updateControllerProvider));
  if (newVersion && release == null) {
    return;
  }
  final bool phone =
      resolveShellLayout(Theme.of(context).platform) == ShellLayout.bottomBar;
  if (phone) {
    await showPhoneSheet<void>(
      context,
      builder: (BuildContext sheetContext) =>
          UpdateNotesSheet(newVersion: newVersion, release: release),
    );
    return;
  }
  final FocusNode? opener = FocusManager.instance.primaryFocus;
  await showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: closeLabel,
    barrierColor: Palette.toolbarInk.withValues(alpha: _scrimAlpha),
    pageBuilder:
        (
          BuildContext dialogContext,
          Animation<double> animation,
          Animation<double> secondaryAnimation,
        ) => DialogHost(
          child: UpdateNotesPanel(newVersion: newVersion, release: release),
        ),
  );
  if (opener != null && (opener.context?.mounted ?? false)) {
    opener.requestFocus();
  }
}

class _NotesContent {
  const _NotesContent({
    required this.kicker,
    required this.version,
    required this.meta,
    required this.notes,
  });

  final String kicker;
  final String version;
  final String meta;
  final ReleaseNotes? notes;
}

_NotesContent _content(
  WidgetRef ref, {
  required bool newVersion,
  required ReleaseInfo? release,
  required TargetPlatform platform,
}) {
  if (newVersion) {
    final ReleaseInfo shown =
        _releaseOf(ref.watch(updateControllerProvider)) ?? release!;
    final InstallRoute? route = ref.watch(updateRouteProvider).value;
    final int? size = route == InstallRoute.googlePlay
        ? null
        : _downloadSize(ref, shown, platform);
    return _NotesContent(
      kicker: updateAvailableKicker,
      version: shown.version.toString(),
      meta:
          '${releasedLine(shown.publishedAt)}'
          '${size == null ? '' : downloadSizeSuffix(size)}',
      notes: shown.notes,
    );
  }
  final String version = ref.watch(installedAppProvider).value?.version ?? '';
  final AsyncValue<ChangelogSection?> section = ref.watch(
    installedReleaseNotesProvider,
  );
  final DateTime? date = section.value?.date;
  return _NotesContent(
    kicker: releaseNotesKicker,
    version: version,
    meta: date == null ? '' : releasedLine(date),
    notes: section.hasValue
        ? section.value?.notes ?? ReleaseNotes.empty
        : section.hasError
        ? ReleaseNotes.empty
        : null,
  );
}

enum _UpdateStep {
  ready,
  preparing,
  downloading,
  verifying,
  failed;

  bool get busy => switch (this) {
    _UpdateStep.preparing ||
    _UpdateStep.downloading ||
    _UpdateStep.verifying => true,
    _UpdateStep.ready || _UpdateStep.failed => false,
  };
}

class _Footing {
  const _Footing({
    required this.route,
    required this.step,
    required this.note,
    required this.fraction,
  });

  final InstallRoute? route;
  final _UpdateStep step;
  final String note;
  final double? fraction;

  bool get busy => step.busy;

  String get actionLabel {
    final InstallRoute? shownRoute = route;
    final double? shownFraction = fraction;
    return switch (step) {
      _UpdateStep.ready => shownRoute == null ? '' : routeAction(shownRoute),
      _UpdateStep.preparing => gettingReadyLabel,
      _UpdateStep.downloading =>
        shownFraction == null
            ? downloadingUnknown
            : downloadingStepLabel(shownFraction),
      _UpdateStep.verifying => checkingDownloadLabel,
      _UpdateStep.failed => tryAgainLabel,
    };
  }

  String? get actionValue {
    final double? shownFraction = fraction;
    return step == _UpdateStep.downloading && shownFraction != null
        ? percentSpoken(shownFraction)
        : null;
  }
}

_Footing _footing(
  WidgetRef ref, {
  required ReleaseInfo? release,
  required bool phone,
  required TargetPlatform platform,
}) {
  final UpdateStatus status = ref.watch(updateControllerProvider);
  final InstallRoute? route = ref.watch(updateRouteProvider).value;
  final ReleaseInfo? shown = _releaseOf(status) ?? release;
  final int? size = shown == null ? null : _downloadSize(ref, shown, platform);
  return switch (status) {
    UpdateDownloading(:final double? fraction, :final DownloadStage stage) =>
      _Footing(
        route: route,
        step: switch (stage) {
          DownloadStage.preparing => _UpdateStep.preparing,
          DownloadStage.downloading => _UpdateStep.downloading,
          DownloadStage.verifying => _UpdateStep.verifying,
        },
        note: switch (stage) {
          DownloadStage.preparing => gettingReadyNote,
          DownloadStage.downloading =>
            size == null
                ? downloadingNote(fraction, null)
                : downloadingStepNote(size),
          DownloadStage.verifying => checkingDownloadNote,
        },
        fraction: fraction,
      ),
    UpdateAvailable(:final InstallFailure lastFailure?) => _Footing(
      route: route,
      step: _UpdateStep.failed,
      note: installFailureText(lastFailure),
      fraction: null,
    ),
    _ => _Footing(
      route: route,
      step: _UpdateStep.ready,
      note: route == null ? '' : routeNote(route, phone: phone),
      fraction: null,
    ),
  };
}

class UpdateProgressBar extends StatelessWidget {
  const UpdateProgressBar({
    super.key,
    required this.fraction,
    this.height = updateNotesProgressHeight,
  });

  final double? fraction;
  final double height;

  @override
  Widget build(BuildContext context) {
    final FieldNotesColors colors = context.colors;
    final BorderRadius radius = BorderRadius.all(Radius.circular(height / 2));
    final double filled = (fraction ?? 0).clamp(0.0, 1.0);
    return ExcludeSemantics(
      child: SizedBox(
        height: height,
        child: OutlinedSurface(
          color: colors.cardBright,
          borderRadius: radius,
          borderColor: colors.line,
          child: Align(
            alignment: Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: filled,
              heightFactor: 1,
              child: const ColoredBox(color: Palette.coral),
            ),
          ),
        ),
      ),
    );
  }
}

class UpdateNotesPanel extends ConsumerStatefulWidget {
  const UpdateNotesPanel({super.key, required this.newVersion, this.release});

  final bool newVersion;
  final ReleaseInfo? release;

  @override
  ConsumerState<UpdateNotesPanel> createState() => _UpdateNotesPanelState();
}

class _UpdateNotesPanelState extends ConsumerState<UpdateNotesPanel> {
  final FocusNode _actionFocus = FocusNode(debugLabel: 'update-notes-action');

  @override
  void dispose() {
    _actionFocus.dispose();
    super.dispose();
  }

  void _keepActionFocus(UpdateStatus? previous, UpdateStatus next) {
    if (!_actionFocus.hasFocus) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((Duration _) {
      if (mounted && !_actionFocus.hasFocus) {
        _actionFocus.requestFocus();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final FieldNotesColors colors = context.colors;
    final TargetPlatform platform = Theme.of(context).platform;
    final bool newVersion = widget.newVersion;
    if (newVersion) {
      ref.listen<UpdateStatus>(updateControllerProvider, _keepActionFocus);
    }
    final _NotesContent content = _content(
      ref,
      newVersion: newVersion,
      release: widget.release,
      platform: platform,
    );
    final _Footing? footing = newVersion
        ? _footing(
            ref,
            release: widget.release,
            phone: false,
            platform: platform,
          )
        : null;
    final bool locked = footing?.busy ?? false;
    final InstallRoute? route = footing?.route;
    void close() {
      if (!locked) {
        Navigator.of(context).maybePop();
      }
    }

    void act() {
      if (!locked && route != null) {
        ref.read(updateControllerProvider.notifier).install();
      }
    }

    final Size window = MediaQuery.sizeOf(context);
    final double width = math.max(
      0,
      math.min(
        updateNotesPanelMaxWidth,
        window.width - updateNotesPanelSideRoom,
      ),
    );
    final double maxHeight = math.max(
      0,
      window.height - updateNotesPanelHeightRoom,
    );
    return PopScope<Object?>(
      canPop: !locked,
      child: CallbackShortcuts(
        bindings: <ShortcutActivator, VoidCallback>{
          const SingleActivator(LogicalKeyboardKey.escape): close,
          if (newVersion) ...<ShortcutActivator, VoidCallback>{
            const SingleActivator(LogicalKeyboardKey.enter): act,
            const SingleActivator(LogicalKeyboardKey.numpadEnter): act,
          },
        },
        child: FocusTraversalGroup(
          child: Center(
            child: SizedBox(
              width: width,
              child: ConstrainedBox(
                constraints: BoxConstraints(maxHeight: maxHeight),
                child: Semantics(
                  scopesRoute: true,
                  namesRoute: true,
                  explicitChildNodes: true,
                  label: notesTitle(content.version),
                  child: OutlinedSurface(
                    key: updateNotesPanelKey,
                    color: colors.cardWarm,
                    borderRadius: const BorderRadius.all(
                      Radius.circular(_panelRadius),
                    ),
                    borderColor: colors.line,
                    borderWidth: _panelBorder,
                    boxShadow: context.shadows.hero,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        Padding(
                          padding: _desktopHeaderPadding,
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Expanded(
                                child: _NotesHeader(
                                  content: content,
                                  phone: false,
                                ),
                              ),
                              _CloseButton(
                                autofocus: !newVersion,
                                onPressed: locked ? null : close,
                              ),
                            ],
                          ),
                        ),
                        const Padding(
                          padding: _desktopRulePadding,
                          child: DashedDivider(),
                        ),
                        Flexible(
                          child: SingleChildScrollView(
                            padding: _desktopNotesPadding,
                            child: _NotesBody(content: content, phone: false),
                          ),
                        ),
                        if (footing != null)
                          _DesktopFooter(
                            footing: footing,
                            actionFocus: _actionFocus,
                            onLater: locked ? null : close,
                            onAct: locked || route == null ? null : act,
                          ),
                      ],
                    ),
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

class UpdateNotesSheet extends ConsumerWidget {
  const UpdateNotesSheet({super.key, required this.newVersion, this.release});

  final bool newVersion;
  final ReleaseInfo? release;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final TargetPlatform platform = Theme.of(context).platform;
    final _NotesContent content = _content(
      ref,
      newVersion: newVersion,
      release: release,
      platform: platform,
    );
    final _Footing? footing = newVersion
        ? _footing(ref, release: release, phone: true, platform: platform)
        : null;
    final bool locked = footing?.busy ?? false;
    final InstallRoute? route = footing?.route;
    void close() {
      if (!locked) {
        Navigator.of(context).maybePop();
      }
    }

    return PopScope<Object?>(
      canPop: !locked,
      child: PhoneSheet(
        key: updateNotesSheetKey,
        header: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Padding(
              padding: _phoneHeaderPadding,
              child: _NotesHeader(content: content, phone: true),
            ),
            const Padding(padding: _phoneRulePadding, child: DashedDivider()),
          ],
        ),
        aboveFooter: footing == null
            ? null
            : Padding(
                key: updateNotesFooterKey,
                padding: _phoneNotePadding,
                child: _StepNote(footing: footing, phone: true),
              ),
        footerDirection: Axis.vertical,
        footerPadding: _phoneFooterPadding,
        actions: footing == null
            ? <Widget>[
                _SheetButton(
                  key: updateNotesCloseKey,
                  label: closeLabel,
                  height: updateNotesPhoneSecondaryHeight,
                  onPressed: close,
                ),
              ]
            : <Widget>[
                _UpdateAction(
                  key: updateNotesActionKey,
                  footing: footing,
                  phone: true,
                  onPressed: locked || route == null
                      ? null
                      : () => ref
                            .read(updateControllerProvider.notifier)
                            .install(),
                ),
                _SheetButton(
                  key: updateNotesLaterKey,
                  label: laterLabel,
                  height: updateNotesPhoneSecondaryHeight,
                  onPressed: locked ? null : close,
                ),
              ],
        child: Padding(
          padding: _phoneNotesPadding,
          child: _NotesBody(content: content, phone: true),
        ),
      ),
    );
  }
}

class _NotesHeader extends StatelessWidget {
  const _NotesHeader({required this.content, required this.phone});

  final _NotesContent content;
  final bool phone;

  @override
  Widget build(BuildContext context) {
    final FieldNotesColors colors = context.colors;
    final double tile = phone ? updateNotesPhoneTile : updateNotesDesktopTile;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Container(
          key: updateNotesTileKey,
          width: tile,
          height: tile,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: Palette.coral.withValues(alpha: _tileFillAlpha),
            border: Border.all(
              color: Palette.coral.withValues(alpha: _tileBorderAlpha),
              width: Shapes.outlineWidth,
            ),
            borderRadius: const BorderRadius.all(Radius.circular(_tileRadius)),
          ),
          child: SettingsIcon(
            SettingsGlyph.download,
            size: _tileIcon,
            color: colors.accentInk,
          ),
        ),
        const SizedBox(width: _tileGap),
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                content.kicker,
                style: context.textStyles.pageEyebrowAccent.copyWith(
                  fontSize: phone ? _phoneKicker : _desktopKicker,
                  color: colors.accentInk,
                ),
              ),
              Semantics(
                header: true,
                child: Text(
                  notesTitle(content.version),
                  style: context.textStyles.headlineSerif.copyWith(
                    fontSize: phone ? _phoneTitle : _desktopTitle,
                    fontWeight: FontWeight.w500,
                    height: _titleHeight,
                    color: colors.ink,
                  ),
                ),
              ),
              if (content.meta.isNotEmpty) ...<Widget>[
                const SizedBox(height: _metaGap),
                Text(
                  content.meta,
                  style: context.textStyles.captionSans.copyWith(
                    fontSize: _metaSize,
                    color: colors.muted,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _NotesBody extends StatelessWidget {
  const _NotesBody({required this.content, required this.phone});

  final _NotesContent content;
  final bool phone;

  @override
  Widget build(BuildContext context) {
    final FieldNotesColors colors = context.colors;
    final ReleaseNotes? notes = content.notes;
    if (notes == null) {
      return const SizedBox.shrink();
    }
    final TextStyle introStyle = context.textStyles.bodySerif.copyWith(
      fontSize: phone ? _phoneIntroSize : _desktopIntroSize,
      fontWeight: FontWeight.w400,
      height: phone ? _phoneIntroHeight : _desktopIntroHeight,
      color: colors.ink,
    );
    final TextStyle groupStyle = context.textStyles.sectionHeaderAccent
        .copyWith(fontSize: _groupTitleSize, color: colors.sage);
    final TextStyle itemStyle = context.textStyles.bodySans.copyWith(
      fontSize: _itemSize,
      fontWeight: FontWeight.w400,
      height: _itemHeight,
      color: colors.ink,
    );
    if (notes.isEmpty) {
      return Text(noNotesText(content.version), style: introStyle);
    }
    final double introWidth = _characters(
      context,
      introStyle,
      _introCharacters,
    );
    final double itemWidth = _characters(context, itemStyle, _itemCharacters);
    final double dotTop = math.max(
      0,
      (_itemSize * _itemHeight * MediaQuery.textScalerOf(context).scale(1) -
              _itemDot) /
          2,
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        if (notes.intro.isNotEmpty)
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: introWidth),
            child: Text(notes.intro, style: introStyle),
          ),
        for (int index = 0; index < notes.groups.length; index++) ...<Widget>[
          SizedBox(
            height: index == 0
                ? (notes.intro.isEmpty ? 0 : _introGap)
                : _groupGap,
          ),
          Text(notes.groups[index].title, style: groupStyle),
          const SizedBox(height: _groupTitleGap),
          for (final String item in notes.groups[index].items)
            Padding(
              padding: const EdgeInsets.only(bottom: _itemGap),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Padding(
                    padding: EdgeInsets.only(top: dotTop),
                    child: const SizedBox.square(
                      dimension: _itemDot,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: Palette.coral,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: _itemDotGap),
                  Flexible(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: itemWidth),
                      child: Text(item, style: itemStyle),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ],
    );
  }
}

class _StepNote extends StatelessWidget {
  const _StepNote({required this.footing, required this.phone});

  final _Footing footing;
  final bool phone;

  @override
  Widget build(BuildContext context) {
    final FieldNotesColors colors = context.colors;
    final bool failed = footing.step == _UpdateStep.failed;
    final Color ink = failed ? colors.accentInk : colors.mutedDeep;
    return Semantics(
      container: true,
      liveRegion: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          if (failed) ...<Widget>[
            Icon(Icons.error_outline_rounded, size: _noteIcon, color: ink),
            const SizedBox(width: _noteIconGap),
          ],
          Expanded(
            child: Text(
              footing.note,
              key: updateNotesNoteKey,
              style: context.textStyles.captionSans.copyWith(
                fontSize: phone ? _phoneNoteSize : _footerNoteSize,
                height: _noteHeight,
                fontWeight: failed ? FontWeight.w600 : null,
                color: ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DesktopFooter extends StatelessWidget {
  const _DesktopFooter({
    required this.footing,
    required this.actionFocus,
    required this.onLater,
    required this.onAct,
  });

  final _Footing footing;
  final FocusNode actionFocus;
  final VoidCallback? onLater;
  final VoidCallback? onAct;

  @override
  Widget build(BuildContext context) {
    final FieldNotesColors colors = context.colors;
    return ColoredBox(
      key: updateNotesFooterKey,
      color: colors.panelTop,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          DashedDivider(thickness: _footerRuleThickness, color: colors.ink22),
          Padding(
            padding: _desktopFooterPadding,
            child: Row(
              children: <Widget>[
                Expanded(child: _StepNote(footing: footing, phone: false)),
                const SizedBox(width: _footerButtonGap),
                _LaterButton(key: updateNotesLaterKey, onPressed: onLater),
                const SizedBox(width: _footerButtonGap),
                _UpdateAction(
                  key: updateNotesActionKey,
                  footing: footing,
                  phone: false,
                  focusNode: actionFocus,
                  autofocus: true,
                  onPressed: onAct,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _UpdateAction extends StatelessWidget {
  const _UpdateAction({
    super.key,
    required this.footing,
    required this.phone,
    required this.onPressed,
    this.focusNode,
    this.autofocus = false,
  });

  final _Footing footing;
  final bool phone;
  final VoidCallback? onPressed;
  final FocusNode? focusNode;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    final FieldNotesColors colors = context.colors;
    final bool still = MediaQuery.disableAnimationsOf(context);
    final _UpdateStep step = footing.step;
    final String text = footing.actionLabel;
    final Color fill = Palette.coral;
    final Color onFill = Palette.onAccent;
    final Color track = colors.cardBright;
    final Color onTrack = colors.ink;
    final FocusRingSurface fillSurface =
        ThemeData.estimateBrightnessForColor(fill) == Brightness.dark
        ? FocusRingSurface.dark
        : FocusRingSurface.light;
    final BorderRadius radius = BorderRadius.all(
      Radius.circular(phone ? _phoneButtonRadius : _desktopActionRadius),
    );
    final TextStyle style = context.textStyles.buttonSans.copyWith(
      fontSize: phone ? _phoneButtonLabel : _desktopActionLabel,
    );
    final bool spins =
        step == _UpdateStep.preparing || step == _UpdateStep.verifying;

    Widget label(Color ink) => Padding(
      padding: _actionPadding,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          if (spins) ...<Widget>[
            _Spinner(color: ink, still: still),
            const SizedBox(width: _spinnerGap),
          ],
          Flexible(
            child: Text(
              text,
              textAlign: TextAlign.center,
              style: style.copyWith(color: ink),
            ),
          ),
        ],
      ),
    );

    final Widget face = step == _UpdateStep.downloading
        ? TweenAnimationBuilder<double>(
            tween: Tween<double>(end: (footing.fraction ?? 0).clamp(0.0, 1.0)),
            duration: still ? Duration.zero : _fillGlide,
            curve: Curves.easeOut,
            builder: (BuildContext context, double filled, Widget? child) =>
                Stack(
                  fit: StackFit.passthrough,
                  children: <Widget>[
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: track,
                        borderRadius: radius,
                      ),
                      child: Center(child: label(onTrack)),
                    ),
                    Positioned.fill(
                      child: LayoutBuilder(
                        builder:
                            (BuildContext context, BoxConstraints bounds) =>
                                Align(
                                  alignment: AlignmentDirectional.centerStart,
                                  child: SizedBox(
                                    key: updateNotesProgressKey,
                                    width: bounds.maxWidth * filled,
                                    height: bounds.maxHeight,
                                    child: ClipRect(
                                      child: OverflowBox(
                                        alignment:
                                            AlignmentDirectional.centerStart,
                                        minWidth: bounds.maxWidth,
                                        maxWidth: bounds.maxWidth,
                                        child: DecoratedBox(
                                          decoration: BoxDecoration(
                                            color: fill,
                                            borderRadius: radius,
                                          ),
                                          child: Center(child: label(onFill)),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                      ),
                    ),
                  ],
                ),
          )
        : DecoratedBox(
            decoration: BoxDecoration(
              color: fill,
              borderRadius: radius,
              boxShadow: footing.busy ? null : context.shadows.emphasis,
            ),
            child: Center(child: label(onFill)),
          );

    final Widget sized = ConstrainedBox(
      constraints: BoxConstraints(
        minHeight: phone ? updateNotesPhoneActionHeight : _desktopActionHeight,
        minWidth: phone ? double.infinity : _desktopActionMinWidth,
      ),
      child: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          borderRadius: radius,
          border: Border.all(color: colors.line, width: Shapes.outlineWidth),
        ),
        child: face,
      ),
    );

    if (footing.busy) {
      return Semantics(
        container: true,
        button: true,
        enabled: false,
        liveRegion: true,
        label: text,
        value: footing.actionValue,
        child: ExcludeSemantics(
          child: MouseRegion(
            cursor: SystemMouseCursors.progress,
            child: Focus(
              focusNode: focusNode,
              includeSemantics: false,
              child: sized,
            ),
          ),
        ),
      );
    }
    return Pressable(
      label: text,
      onPressed: onPressed,
      focusNode: focusNode,
      autofocus: autofocus,
      surface: fillSurface,
      borderRadius: radius,
      paintsHover: false,
      liveRegion: true,
      builder: (BuildContext context, bool hovered) => HoverFill(
        hovered: hovered,
        surface: fillSurface,
        borderRadius: radius,
        position: DecorationPosition.foreground,
        child: sized,
      ),
    );
  }
}

class _Spinner extends StatelessWidget {
  const _Spinner({required this.color, required this.still});

  final Color color;
  final bool still;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: _spinnerSize,
    child: CircularProgressIndicator(
      value: still ? _spinnerStillValue : null,
      strokeWidth: _spinnerStroke,
      color: color,
      backgroundColor: color.withValues(alpha: _spinnerTrackAlpha),
    ),
  );
}

class _LaterButton extends StatelessWidget {
  const _LaterButton({super.key, required this.onPressed});

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final FieldNotesColors colors = context.colors;
    final bool enabled = onPressed != null;
    const BorderRadius radius = BorderRadius.all(
      Radius.circular(Shapes.radiusControl),
    );
    return Pressable(
      label: laterLabel,
      onPressed: onPressed,
      borderRadius: radius,
      paintsHover: false,
      builder: (BuildContext context, bool hovered) => DecoratedBox(
        decoration: BoxDecoration(
          color: colors.cardWarm,
          border: context.shadows.outline,
          borderRadius: radius,
        ),
        child: HoverFill(
          hovered: hovered,
          borderRadius: radius,
          position: DecorationPosition.background,
          child: Padding(
            padding: _laterPadding,
            child: Text(
              laterLabel,
              textAlign: TextAlign.center,
              style: context.textStyles.buttonSans.copyWith(
                color: enabled ? colors.ink : colors.muted,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CloseButton extends StatelessWidget {
  const _CloseButton({required this.onPressed, this.autofocus = false});

  final VoidCallback? onPressed;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    final bool enabled = onPressed != null;
    const BorderRadius radius = BorderRadius.all(
      Radius.circular(updateNotesCloseSize / 2),
    );
    return Pressable(
      includeFocusSemantics: false,
      key: updateNotesCloseKey,
      label: closeLabel,
      tooltip: closeTooltip,
      onPressed: onPressed,
      autofocus: autofocus,
      shape: HoverShape.circle,
      borderRadius: radius,
      child: SizedBox.square(
        dimension: updateNotesCloseSize,
        child: Icon(
          Icons.close_rounded,
          size: _closeIcon,
          color: enabled ? context.colors.mutedDeep : context.colors.muted,
        ),
      ),
    );
  }
}

class _SheetButton extends StatelessWidget {
  const _SheetButton({
    super.key,
    required this.label,
    required this.height,
    required this.onPressed,
  });

  final String label;
  final double height;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final FieldNotesColors colors = context.colors;
    final bool enabled = onPressed != null;
    const BorderRadius radius = BorderRadius.all(
      Radius.circular(_phoneButtonRadius),
    );
    return Pressable(
      includeFocusSemantics: false,
      label: label,
      onPressed: onPressed,
      borderRadius: radius,
      paintsHover: false,
      builder: (BuildContext context, bool hovered) => Container(
        constraints: BoxConstraints(minHeight: height),
        decoration: BoxDecoration(
          color: colors.cardBright,
          border: Border.all(color: colors.line, width: Shapes.outlineWidth),
          borderRadius: radius,
        ),
        child: HoverFill(
          hovered: hovered,
          borderRadius: radius,
          position: DecorationPosition.background,
          child: Center(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.textStyles.buttonSans.copyWith(
                fontSize: _phoneButtonLabel,
                color: enabled ? colors.ink : colors.muted,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
