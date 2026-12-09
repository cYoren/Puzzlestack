// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'crossing_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(CrossingNotifier)
final crossingProvider = CrossingNotifierProvider._();

final class CrossingNotifierProvider
    extends $NotifierProvider<CrossingNotifier, CrossingState> {
  CrossingNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'crossingProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$crossingNotifierHash();

  @$internal
  @override
  CrossingNotifier create() => CrossingNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(CrossingState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<CrossingState>(value),
    );
  }
}

String _$crossingNotifierHash() => r'0ed48adcec74f8d3c67ad8dea64aca6ef90f00fe';

abstract class _$CrossingNotifier extends $Notifier<CrossingState> {
  CrossingState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<CrossingState, CrossingState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<CrossingState, CrossingState>,
              CrossingState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
