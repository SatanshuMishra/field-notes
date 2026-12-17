// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'find_session.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(FindSession)
final findSessionProvider = FindSessionProvider._();

final class FindSessionProvider
    extends $NotifierProvider<FindSession, FindSessionState> {
  FindSessionProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'findSessionProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$findSessionHash();

  @$internal
  @override
  FindSession create() => FindSession();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(FindSessionState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<FindSessionState>(value),
    );
  }
}

String _$findSessionHash() => r'8730fbe107012b7ceadf3de1a2f10e545f879b05';

abstract class _$FindSession extends $Notifier<FindSessionState> {
  FindSessionState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<FindSessionState, FindSessionState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<FindSessionState, FindSessionState>,
              FindSessionState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

@ProviderFor(findJournal)
final findJournalProvider = FindJournalProvider._();

final class FindJournalProvider
    extends
        $FunctionalProvider<
          AsyncValue<FindJournal>,
          AsyncValue<FindJournal>,
          AsyncValue<FindJournal>
        >
    with $Provider<AsyncValue<FindJournal>> {
  FindJournalProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'findJournalProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$findJournalHash();

  @$internal
  @override
  $ProviderElement<AsyncValue<FindJournal>> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  AsyncValue<FindJournal> create(Ref ref) {
    return findJournal(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AsyncValue<FindJournal> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AsyncValue<FindJournal>>(value),
    );
  }
}

String _$findJournalHash() => r'fff08c1e48bad77c6aec0a6ceae7461c9eb25ca4';

@ProviderFor(findChosenResults)
final findChosenResultsProvider = FindChosenResultsProvider._();

final class FindChosenResultsProvider
    extends
        $FunctionalProvider<
          AsyncValue<FindResults>,
          AsyncValue<FindResults>,
          AsyncValue<FindResults>
        >
    with $Provider<AsyncValue<FindResults>> {
  FindChosenResultsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'findChosenResultsProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$findChosenResultsHash();

  @$internal
  @override
  $ProviderElement<AsyncValue<FindResults>> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  AsyncValue<FindResults> create(Ref ref) {
    return findChosenResults(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AsyncValue<FindResults> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AsyncValue<FindResults>>(value),
    );
  }
}

String _$findChosenResultsHash() => r'39fac770c4877c39b20de32b5f9a73ec7e2505e4';

@ProviderFor(findChipAvailability)
final findChipAvailabilityProvider = FindChipAvailabilityProvider._();

final class FindChipAvailabilityProvider
    extends
        $FunctionalProvider<
          AsyncValue<FindAvailability>,
          AsyncValue<FindAvailability>,
          AsyncValue<FindAvailability>
        >
    with $Provider<AsyncValue<FindAvailability>> {
  FindChipAvailabilityProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'findChipAvailabilityProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$findChipAvailabilityHash();

  @$internal
  @override
  $ProviderElement<AsyncValue<FindAvailability>> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  AsyncValue<FindAvailability> create(Ref ref) {
    return findChipAvailability(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AsyncValue<FindAvailability> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AsyncValue<FindAvailability>>(value),
    );
  }
}

String _$findChipAvailabilityHash() =>
    r'c79773b19b0e36dc7b8471857ea68cb0ade1695c';

@ProviderFor(findAppliedResults)
final findAppliedResultsProvider = FindAppliedResultsProvider._();

final class FindAppliedResultsProvider
    extends
        $FunctionalProvider<
          AsyncValue<FindResults>,
          AsyncValue<FindResults>,
          AsyncValue<FindResults>
        >
    with $Provider<AsyncValue<FindResults>> {
  FindAppliedResultsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'findAppliedResultsProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$findAppliedResultsHash();

  @$internal
  @override
  $ProviderElement<AsyncValue<FindResults>> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  AsyncValue<FindResults> create(Ref ref) {
    return findAppliedResults(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AsyncValue<FindResults> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AsyncValue<FindResults>>(value),
    );
  }
}

String _$findAppliedResultsHash() =>
    r'2445e52b9701f029cbcd8ba40ad430d90a47f3cf';

@ProviderFor(findAppliedEmpty)
final findAppliedEmptyProvider = FindAppliedEmptyProvider._();

final class FindAppliedEmptyProvider
    extends $FunctionalProvider<bool, bool, bool>
    with $Provider<bool> {
  FindAppliedEmptyProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'findAppliedEmptyProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$findAppliedEmptyHash();

  @$internal
  @override
  $ProviderElement<bool> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  bool create(Ref ref) {
    return findAppliedEmpty(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(bool value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<bool>(value),
    );
  }
}

String _$findAppliedEmptyHash() => r'233ab786189f8fe482108c2a8bc11d798d9278ba';
