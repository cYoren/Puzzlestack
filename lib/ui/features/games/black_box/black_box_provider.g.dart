// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'black_box_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(BlackBoxNotifier)
final blackBoxProvider = BlackBoxNotifierProvider._();

final class BlackBoxNotifierProvider
    extends $NotifierProvider<BlackBoxNotifier, BlackBoxState> {
  BlackBoxNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'blackBoxProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$blackBoxNotifierHash();

  @$internal
  @override
  BlackBoxNotifier create() => BlackBoxNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(BlackBoxState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<BlackBoxState>(value),
    );
  }
}

String _$blackBoxNotifierHash() => r'234670e48000968745b1fc00568907f26a09bc3a';

abstract class _$BlackBoxNotifier extends $Notifier<BlackBoxState> {
  BlackBoxState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<BlackBoxState, BlackBoxState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<BlackBoxState, BlackBoxState>,
              BlackBoxState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
