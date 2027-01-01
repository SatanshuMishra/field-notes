import 'package:field_notes/app/shell/shell_layout.dart';
import 'package:field_notes/design/feedback/feedback.dart';
import 'package:field_notes/state/journal_providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'find_desktop_page.dart';
import 'find_phone_page.dart';
import 'find_session.dart';
import 'search_entries_provider.dart';

const String searchPhoneEyebrow = findEyebrow;

const String searchPhoneTitle = findTitle;

const String findLoadingMessage = 'Loading your days…';

const String findLoadFailedTitle = 'Your days could not be loaded right now.';

const String findLoadFailedMessage =
    'Your logs are safe. Try again in a moment.';

const String findNoLogsTitle = 'No logs yet.';

const String findNoLogsMessage = 'Start journaling and your logs appear here.';

const double _phoneInset = 14;
const double _phoneHeaderGap = 6;
const EdgeInsets _desktopPadding = EdgeInsets.fromLTRB(16, 16, 16, 10);
const double _desktopHeaderGap = 14;

enum _JournalState { loading, failed, empty, ready }

_JournalState _journalStateOf(AsyncValue<FindJournal> journal) {
  if (journal.hasError) {
    return journal.isLoading ? _JournalState.loading : _JournalState.failed;
  }
  final FindJournal? loaded = journal.value;
  if (loaded == null) {
    return _JournalState.loading;
  }
  return loaded.hasLogs ? _JournalState.ready : _JournalState.empty;
}

class SearchScreen extends ConsumerWidget {
  const SearchScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bool phone =
        resolveShellLayout(Theme.of(context).platform) == ShellLayout.bottomBar;
    final _JournalState state = _journalStateOf(ref.watch(findJournalProvider));
    final Widget block = switch (state) {
      _JournalState.ready =>
        phone ? const FindPhonePage() : const FindDesktopPage(),
      _JournalState.loading => const StateBlock.loading(
        message: findLoadingMessage,
      ),
      _JournalState.failed => StateBlock.error(
        title: findLoadFailedTitle,
        message: findLoadFailedMessage,
        onRetry: () {
          ref
            ..invalidate(allDaysProvider)
            ..invalidate(searchAllEntriesProvider);
        },
      ),
      _JournalState.empty => const StateBlock.empty(
        title: findNoLogsTitle,
        message: findNoLogsMessage,
      ),
    };
    if (state == _JournalState.ready) {
      return block;
    }
    return phone
        ? _PhoneStateFrame(block: block)
        : _DesktopStateFrame(block: block);
  }
}

class _PhoneStateFrame extends StatelessWidget {
  const _PhoneStateFrame({required this.block});

  final Widget block;

  @override
  Widget build(BuildContext context) {
    final EdgeInsets padding = MediaQuery.paddingOf(context);
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        _phoneInset,
        padding.top + _phoneHeaderGap,
        _phoneInset,
        padding.bottom + _phoneInset,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          findPageHeader,
          const SizedBox(height: _phoneInset),
          block,
        ],
      ),
    );
  }
}

class _DesktopStateFrame extends StatelessWidget {
  const _DesktopStateFrame({required this.block});

  final Widget block;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: _desktopPadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          findPageHeader,
          const SizedBox(height: _desktopHeaderGap),
          block,
        ],
      ),
    );
  }
}
