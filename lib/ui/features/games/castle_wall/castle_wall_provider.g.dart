// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'castle_wall_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(CastleWallNotifier)
final castleWallProvider = CastleWallNotifierProvider._();

final class CastleWallNotifierProvider
    extends $NotifierProvider<CastleWallNotifier, CastleWallState> {
  CastleWallNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'castleWallProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$castleWallNotifierHash();

  @$internal
  @override
  CastleWallNotifier create() => CastleWallNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(CastleWallState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<CastleWallState>(value),
    );
  }
}

String _$castleWallNotifierHash() =>
    r'4bd1c1752968f9d22c970d11836f1b562a0e14aa';

abstract class _$CastleWallNotifier extends $Notifier<CastleWallState> {
  CastleWallState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<CastleWallState, CastleWallState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<CastleWallState, CastleWallState>,
              CastleWallState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
