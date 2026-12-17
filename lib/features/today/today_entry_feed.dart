import 'dart:async';

import 'package:field_notes/design/feedback/feedback.dart';
import 'package:field_notes/design/tokens/tokens.dart';
import 'package:field_notes/design/widgets/widgets.dart';
import 'package:field_notes/domain/models/models.dart';
import 'package:field_notes/domain/repositories/journal_repository.dart';
import 'package:field_notes/features/capture/text/text_composer_sheet.dart';
import 'package:field_notes/features/day_detail/day_detail_edit_note.dart';
import 'package:field_notes/features/entry_cards/entry_cards.dart';
import 'package:field_notes/features/entry_cards/task_toggle.dart';
import 'package:field_notes/features/log_viewer/log_viewer.dart';
import 'package:field_notes/state/state.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'today_providers.dart';

const String todayFeedEmptyHeadline = 'Nothing planted yet today';
const String todayFeedEmptyMessage =
    'Capture a moment — write it, speak it, or film it.';
const String todayFeedErrorMessage = "Couldn't load today's entries.";
const String todayMediaErrorMessage = "Couldn't load your media library.";
const String todayDeleteTitle = 'Delete this log?';
const String todayDeleteMessage = "It's gone for good, on every device.";
const String todayKeepLabel = 'Keep it';
const String todayDeleteLabel = 'Delete';
const String todayDeletedMessage = 'Entry deleted';
const String todayDeleteFailedMessage =
    "Couldn't delete that entry. Please try again.";

const double _feedCardGap = 12;

class _PendingMediaResolver implements MediaResolver {
  const _PendingMediaResolver();

  @override
  Future<ResolvedMedia> resolve(String? mediaId) =>
      Completer<ResolvedMedia>().future;

  @override
  ResolvedMedia? resolved(String? mediaId) => null;
}

class TodayEntryFeed extends ConsumerWidget {
  const TodayEntryFeed({
    super.key,
    required this.date,
    this.emptyMessage = todayFeedEmptyMessage,
  });

  final String date;
  final String emptyMessage;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<List<Entry>> entriesAsync = ref.watch(
      entriesForDateProvider(date),
    );
    if (entriesAsync.hasError) {
      return _adapter(_message(context, todayFeedErrorMessage));
    }
    if (!entriesAsync.hasValue) {
      return _adapter(const SizedBox.shrink());
    }
    final List<Entry> entries = entriesAsync.requireValue;
    if (entries.isEmpty) {
      return _adapter(
        EmptyStatePlaceholder(
          headline: todayFeedEmptyHeadline,
          message: emptyMessage,
          messageStyle: context.textStyles.captionSans,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 34),
          borderColor: context.colors.ink40,
          borderRadius: Shapes.radiusLg,
        ),
      );
    }

    final AsyncValue<MediaResolver> resolverAsync = ref.watch(
      todayMediaResolverProvider,
    );
    if (resolverAsync.hasError) {
      return _adapter(_message(context, todayMediaErrorMessage));
    }
    final MediaResolver resolver =
        resolverAsync.value ?? const _PendingMediaResolver();

    return SliverList.builder(
      itemCount: entries.length,
      addSemanticIndexes: false,
      findChildIndexCallback: (Key key) {
        final int index = entries.indexWhere(
          (Entry entry) => key == ValueKey<String>(entry.id),
        );
        return index < 0 ? null : index;
      },
      itemBuilder: (BuildContext context, int index) {
        final Entry entry = entries[index];
        return Padding(
          key: ValueKey<String>(entry.id),
          padding: EdgeInsets.only(top: index == 0 ? 0 : _feedCardGap),
          child: TodayFeedCardScope(
            child: TodayEntryTile(
              entry: entry,
              date: date,
              resolver: resolver,
              semanticIndex: index,
            ),
          ),
        );
      },
    );
  }

  static Widget _adapter(Widget child) => SliverToBoxAdapter(child: child);

  static Widget _message(BuildContext context, String text) {
    return Text(
      text,
      style: context.textStyles.captionSans.copyWith(
        color: context.colors.dangerInk,
      ),
    );
  }
}

class TodayFeedCardScope extends StatelessWidget {
  const TodayFeedCardScope({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return NoteMeasureScope(fillsWidth: true, child: child);
  }
}

class TodayEntryTile extends ConsumerWidget {
  const TodayEntryTile({
    super.key,
    required this.entry,
    required this.date,
    required this.resolver,
    this.semanticIndex,
  });

  final Entry entry;
  final String date;
  final MediaResolver resolver;
  final int? semanticIndex;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return CompactLogCard(
      entry: entry,
      resolver: resolver,
      density: CompactLogDensity.feed,
      semanticIndex: semanticIndex,
      audioPlayerFactory: ref.watch(todayAudioPlayerFactoryProvider),
      onOpen: () => _open(context),
      onEdit: entry.type == EntryType.text ? () => _edit(context) : null,
      onDelete: () => _delete(context, ref),
      onToggleTask: entry.type == EntryType.text
          ? (int boxOffset) => toggleTaskWithUndo(
              context,
              entry: entry,
              date: date,
              boxOffset: boxOffset,
            )
          : null,
    );
  }

  Future<void> _open(BuildContext context) async {
    await showLogViewer(
      context,
      date: date,
      entryId: entry.id,
      exit: LogViewerExit.close,
    );
  }

  Future<void> _edit(BuildContext context) async {
    await showEditNote(
      context,
      entry: entry,
      date: date,
      exit: ComposerExit.cancel,
    );
  }

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final JournalRepository repository = ref.read(journalRepositoryProvider);
    final BuildContext toastContext =
        ModalRoute.of(context)?.subtreeContext ?? context;
    final bool confirmed = await showConfirmDialog(
      context,
      title: todayDeleteTitle,
      message: todayDeleteMessage,
      confirmLabel: todayDeleteLabel,
      cancelLabel: todayKeepLabel,
      danger: true,
    );
    if (!confirmed) {
      return;
    }
    try {
      await repository.softDeleteEntry(entry.id);
    } catch (error, stackTrace) {
      debugPrint('Today delete failed: $error\n$stackTrace');
      if (toastContext.mounted) {
        showTransientToast(toastContext, todayDeleteFailedMessage);
      }
      return;
    }
    if (toastContext.mounted) {
      showTransientToast(toastContext, todayDeletedMessage);
    }
  }
}
