// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'year_meadow_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(meadowYearLands)
final meadowYearLandsProvider = MeadowYearLandsProvider._();

final class MeadowYearLandsProvider
    extends
        $FunctionalProvider<
          AsyncValue<Map<int, int>>,
          Map<int, int>,
          FutureOr<Map<int, int>>
        >
    with $FutureModifier<Map<int, int>>, $FutureProvider<Map<int, int>> {
  MeadowYearLandsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'meadowYearLandsProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$meadowYearLandsHash();

  @$internal
  @override
  $FutureProviderElement<Map<int, int>> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<Map<int, int>> create(Ref ref) {
    return meadowYearLands(ref);
  }
}

String _$meadowYearLandsHash() => r'19c8e176ae03ceb705780e0fefe6b4bf3a830d9f';

@ProviderFor(meadowReplayedYears)
final meadowReplayedYearsProvider = MeadowReplayedYearsProvider._();

final class MeadowReplayedYearsProvider
    extends
        $FunctionalProvider<AsyncValue<Set<int>>, Set<int>, FutureOr<Set<int>>>
    with $FutureModifier<Set<int>>, $FutureProvider<Set<int>> {
  MeadowReplayedYearsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'meadowReplayedYearsProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$meadowReplayedYearsHash();

  @$internal
  @override
  $FutureProviderElement<Set<int>> $createElement($ProviderPointer pointer) =>
      $FutureProviderElement(pointer);

  @override
  FutureOr<Set<int>> create(Ref ref) {
    return meadowReplayedYears(ref);
  }
}

String _$meadowReplayedYearsHash() =>
    r'a04c0ee44dbc8e49fc7911d919abb8281b698090';

@ProviderFor(yearMeadowMoment)
final yearMeadowMomentProvider = YearMeadowMomentProvider._();

final class YearMeadowMomentProvider
    extends
        $FunctionalProvider<
          AsyncValue<YearMeadowMoment>,
          YearMeadowMoment,
          FutureOr<YearMeadowMoment>
        >
    with $FutureModifier<YearMeadowMoment>, $FutureProvider<YearMeadowMoment> {
  YearMeadowMomentProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'yearMeadowMomentProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$yearMeadowMomentHash();

  @$internal
  @override
  $FutureProviderElement<YearMeadowMoment> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<YearMeadowMoment> create(Ref ref) {
    return yearMeadowMoment(ref);
  }
}

String _$yearMeadowMomentHash() => r'4ade61823114e92249efd3e05f177d42902de726';

@ProviderFor(meadowNeedsPick)
final meadowNeedsPickProvider = MeadowNeedsPickProvider._();

final class MeadowNeedsPickProvider
    extends $FunctionalProvider<int?, int?, int?>
    with $Provider<int?> {
  MeadowNeedsPickProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'meadowNeedsPickProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$meadowNeedsPickHash();

  @$internal
  @override
  $ProviderElement<int?> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  int? create(Ref ref) {
    return meadowNeedsPick(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(int? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<int?>(value),
    );
  }
}

String _$meadowNeedsPickHash() => r'a99eb81676f55fde021c1221879e9ce67d0f4a3e';
