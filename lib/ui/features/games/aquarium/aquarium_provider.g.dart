// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'aquarium_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(AquariumNotifier)
final aquariumProvider = AquariumNotifierProvider._();

final class AquariumNotifierProvider
    extends $NotifierProvider<AquariumNotifier, AquariumState> {
  AquariumNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'aquariumProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$aquariumNotifierHash();

  @$internal
  @override
  AquariumNotifier create() => AquariumNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AquariumState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AquariumState>(value),
    );
  }
}

String _$aquariumNotifierHash() => r'83f28ed4d36378639772060e266f23a5ba206ce7';

abstract class _$AquariumNotifier extends $Notifier<AquariumState> {
  AquariumState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<AquariumState, AquariumState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<AquariumState, AquariumState>,
              AquariumState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
