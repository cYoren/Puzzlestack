// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'bricks_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(BricksNotifier)
final bricksProvider = BricksNotifierProvider._();

final class BricksNotifierProvider
    extends $NotifierProvider<BricksNotifier, BricksState> {
  BricksNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'bricksProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$bricksNotifierHash();

  @$internal
  @override
  BricksNotifier create() => BricksNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(BricksState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<BricksState>(value),
    );
  }
}

String _$bricksNotifierHash() => r'af5dff5b2a30db4f1ca14254ed2a29bc7a69a48f';

abstract class _$BricksNotifier extends $Notifier<BricksState> {
  BricksState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<BricksState, BricksState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<BricksState, BricksState>,
              BricksState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
