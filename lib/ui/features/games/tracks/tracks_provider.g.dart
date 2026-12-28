// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'tracks_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(TracksNotifier)
final tracksProvider = TracksNotifierProvider._();

final class TracksNotifierProvider
    extends $NotifierProvider<TracksNotifier, TracksState> {
  TracksNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'tracksProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$tracksNotifierHash();

  @$internal
  @override
  TracksNotifier create() => TracksNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(TracksState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<TracksState>(value),
    );
  }
}

String _$tracksNotifierHash() => r'adcea52d444d2b34727b3fe76db374e2cd37e648';

abstract class _$TracksNotifier extends $Notifier<TracksState> {
  TracksState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<TracksState, TracksState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<TracksState, TracksState>,
              TracksState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
