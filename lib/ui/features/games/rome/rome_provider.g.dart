// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'rome_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(RomeNotifier)
final romeProvider = RomeNotifierProvider._();

final class RomeNotifierProvider
    extends $NotifierProvider<RomeNotifier, RomeState> {
  RomeNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'romeProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$romeNotifierHash();

  @$internal
  @override
  RomeNotifier create() => RomeNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(RomeState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<RomeState>(value),
    );
  }
}

String _$romeNotifierHash() => r'3a9ba0c04f5188129942146b01a4e32cd514327b';

abstract class _$RomeNotifier extends $Notifier<RomeState> {
  RomeState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<RomeState, RomeState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<RomeState, RomeState>,
              RomeState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
