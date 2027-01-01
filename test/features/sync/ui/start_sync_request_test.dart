import 'dart:async';
import 'dart:convert';

import 'package:drift/native.dart';
import 'package:field_notes/app/theme/app_theme.dart';
import 'package:field_notes/data/crypto/device_keys.dart';
import 'package:field_notes/data/crypto/key_store.dart';
import 'package:field_notes/data/database/app_database.dart';
import 'package:field_notes/data/sync/enrolment/enrolment_service.dart';
import 'package:field_notes/data/sync/relay_client.dart';
import 'package:field_notes/features/sync/ui/start_sync_flow.dart';
import 'package:field_notes/state/sync_providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sync_protocol/sync_protocol.dart';

import '../../../support/sync_overrides.dart';

const Size _phone = Size(384, 832);

Finder _field(String label) => find
    .descendant(
      of: find
          .ancestor(of: find.text(label), matching: find.byType(Column))
          .first,
      matching: find.byType(EditableText),
    )
    .first;

void main() {
  testWidgets('a pasted address and code reach the server formatted', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = _phone;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final AppDatabase database = AppDatabase(NativeDatabase.memory());
    addTearDown(() => tester.runAsync(database.close));
    final List<http.Request> received = <http.Request>[];
    final EnrolmentService enrolment = EnrolmentService(
      database: database,
      keyStore: KeyStore(MemorySecureValues()),
      clientFor: (Uri baseUrl, DeviceKeys? device) => RelayClient(
        baseUrl: baseUrl,
        device: device,
        client: MockClient((http.Request request) async {
          received.add(request);
          return http.Response(
            jsonEncode(
              const InviteRedeemResponse(accountId: 'account-1').toJson(),
            ),
            200,
            headers: <String, String>{'content-type': 'application/json'},
          );
        }),
      ),
      deviceName: () async => 'Field phone',
    );
    late BuildContext host;
    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[
          for (final Override override in syncOffOverrides())
            if (override.origin != enrolmentServiceProvider) override,
          enrolmentServiceProvider.overrideWithValue(enrolment),
        ],
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: fieldNotesTheme(platform: TargetPlatform.android),
          home: Builder(
            builder: (BuildContext context) {
              host = context;
              return const Scaffold(body: SizedBox.expand());
            },
          ),
        ),
      ),
    );
    unawaited(
      showSyncFlow<bool>(
        host,
        builder: (BuildContext _) => const StartSyncFlow(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(
      _field(serverAddressLabel),
      'https://sync.example.com/',
    );
    await tester.enterText(_field(inviteCodeLabel), 'abcd efgh jkmn pq23');
    await tester.pump();
    await tester.tap(find.byKey(startSyncContinueKey));
    await tester.pumpAndSettle();

    expect(received, hasLength(1));
    final http.Request request = received.single;
    expect(request.method, SyncRoutes.redeemInvite.method);
    expect(
      request.url,
      Uri.parse('https://sync.example.com${SyncRoutes.redeemInvite.path()}'),
    );
    final Map<String, Object?> body =
        jsonDecode(request.body) as Map<String, Object?>;
    expect(body['inviteCode'], 'ABCD-EFGH-JKMN-PQ23');
    expect(find.text(recoveryPhraseTitle), findsOneWidget);
  });
}
