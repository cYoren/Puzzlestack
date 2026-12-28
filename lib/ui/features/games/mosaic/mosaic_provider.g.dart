// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'mosaic_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(MosaicNotifier)
final mosaicProvider = MosaicNotifierProvider._();

final class MosaicNotifierProvider
    extends $NotifierProvider<MosaicNotifier, MosaicState> {
  MosaicNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'mosaicProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$mosaicNotifierHash();

  @$internal
  @override
  MosaicNotifier create() => MosaicNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(MosaicState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<MosaicState>(value),
    );
  }
}

String _$mosaicNotifierHash() => r'37e8792b6763cc52ca6efe26059452585e41159f';

abstract class _$MosaicNotifier extends $Notifier<MosaicState> {
  MosaicState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<MosaicState, MosaicState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<MosaicState, MosaicState>,
              MosaicState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
