// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'creek_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(CreekNotifier)
final creekProvider = CreekNotifierProvider._();

final class CreekNotifierProvider
    extends $NotifierProvider<CreekNotifier, CreekState> {
  CreekNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'creekProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$creekNotifierHash();

  @$internal
  @override
  CreekNotifier create() => CreekNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(CreekState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<CreekState>(value),
    );
  }
}

String _$creekNotifierHash() => r'72f5daa18e864b1c1391f49f0d7b72dd5d3187c5';

abstract class _$CreekNotifier extends $Notifier<CreekState> {
  CreekState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<CreekState, CreekState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<CreekState, CreekState>,
              CreekState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
