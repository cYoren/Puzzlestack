// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'stitches_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(StitchesNotifier)
final stitchesProvider = StitchesNotifierProvider._();

final class StitchesNotifierProvider
    extends $NotifierProvider<StitchesNotifier, StitchesState> {
  StitchesNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'stitchesProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$stitchesNotifierHash();

  @$internal
  @override
  StitchesNotifier create() => StitchesNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(StitchesState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<StitchesState>(value),
    );
  }
}

String _$stitchesNotifierHash() => r'0211bf7520f9ff760d497f4ceb3c0017eede05d6';

abstract class _$StitchesNotifier extends $Notifier<StitchesState> {
  StitchesState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<StitchesState, StitchesState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<StitchesState, StitchesState>,
              StitchesState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
