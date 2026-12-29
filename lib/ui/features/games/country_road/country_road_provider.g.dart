// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'country_road_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(CountryRoadNotifier)
final countryRoadProvider = CountryRoadNotifierProvider._();

final class CountryRoadNotifierProvider
    extends $NotifierProvider<CountryRoadNotifier, CountryRoadState> {
  CountryRoadNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'countryRoadProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$countryRoadNotifierHash();

  @$internal
  @override
  CountryRoadNotifier create() => CountryRoadNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(CountryRoadState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<CountryRoadState>(value),
    );
  }
}

String _$countryRoadNotifierHash() =>
    r'2d00a406526d086a93221bb6523b41f0c0222ec3';

abstract class _$CountryRoadNotifier extends $Notifier<CountryRoadState> {
  CountryRoadState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<CountryRoadState, CountryRoadState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<CountryRoadState, CountryRoadState>,
              CountryRoadState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
