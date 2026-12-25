import 'package:field_notes/data/crypto/recovery_phrase.dart';
import 'package:field_notes/data/sync/enrolment/enrolment_service.dart';
import 'package:field_notes/state/sync_providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'pairing_word_fields.dart';
import 'server_address_field.dart';
import 'start_sync_flow.dart';
import 'sync_flow_page.dart';

const String restoreTitle = 'Restore your journal';
const String restoreWordsLabel = 'Your 12 words';
const String restoreHint =
    "Capitals and extra spaces are fine. A word that isn't on the list is "
    'caught before anything is sent.';
const String restoreLabel = 'Restore';

const Key restoreConfirmKey = ValueKey<String>('restore-confirm');

Future<void> restoreJournal(BuildContext context, WidgetRef ref) async {
  final bool? restored = await showSyncFlow<bool>(
    context,
    builder: (BuildContext flowContext) => const RestoreFlow(),
  );
  if (restored == true && context.mounted) {
    await afterSyncTurnedOn(context, ref);
  }
}

class RestoreFlow extends ConsumerStatefulWidget {
  const RestoreFlow({super.key});

  @override
  ConsumerState<RestoreFlow> createState() => _RestoreFlowState();
}

class _RestoreFlowState extends ConsumerState<RestoreFlow> {
  final TextEditingController _address = TextEditingController();
  final List<TextEditingController> _words =
      List<TextEditingController>.unmodifiable(<TextEditingController>[
        for (int index = 0; index < recoveryWordCount; index++)
          TextEditingController(),
      ]);
  String? _error;
  bool _busy = false;

  bool get _readyToRestore =>
      _address.text.trim().isNotEmpty &&
      filledPairingWords(_words) == _words.length;

  @override
  void initState() {
    super.initState();
    _address.addListener(_refresh);
  }

  @override
  void dispose() {
    _address
      ..removeListener(_refresh)
      ..dispose();
    for (final TextEditingController word in _words) {
      word.dispose();
    }
    super.dispose();
  }

  void _refresh() => setState(() {});

  Future<void> _restore() async {
    if (_busy || !_readyToRestore) {
      return;
    }
    final String typed = _address.text.trim();
    final Uri? address = readServerAddress(typed);
    if (address == null) {
      setState(
        () => _error = serverAddressRefusal('$serverAddressPrefix$typed'),
      );
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(restoreServiceProvider)
          .restore(
            relayUrl: address,
            phrase: <String>[
              for (final TextEditingController word in _words) word.text,
            ].join(' '),
          );
      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } on SyncSetupException catch (error) {
      if (mounted) {
        setState(() => _error = error.message);
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final String? error = _error;
    return PopScope<bool>(
      canPop: !_busy,
      child: SyncTaskFrame(
        title: restoreTitle,
        closable: !_busy,
        content: <Widget>[
          SyncFlowPanel(
            children: <Widget>[
              SyncFieldLabel(
                label: serverAddressLabel,
                child: ServerAddressField(
                  controller: _address,
                  enabled: !_busy,
                ),
              ),
            ],
          ),
          SyncFlowPanel(
            children: <Widget>[
              SyncFieldLabel(
                label: restoreWordsLabel,
                child: PairingWordFields(
                  controllers: _words,
                  columns: recoveryWordColumns(context),
                  enabled: !_busy,
                  onChanged: _refresh,
                  onSubmitted: _restore,
                ),
              ),
            ],
          ),
          Text(restoreHint, style: syncFlowHintStyle(context)),
          if (error != null) SyncFlowError(message: error),
        ],
        actions: <SyncFlowAction>[
          SyncFlowAction(
            label: syncCancelLabel,
            onPressed: _busy ? null : () => Navigator.of(context).pop(false),
          ),
          SyncFlowAction(
            key: restoreConfirmKey,
            label: restoreLabel,
            primary: true,
            onPressed: _busy || !_readyToRestore ? null : _restore,
          ),
        ],
      ),
    );
  }
}
