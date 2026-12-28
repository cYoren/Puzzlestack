// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'spokes_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(SpokesNotifier)
final spokesProvider = SpokesNotifierProvider._();

final class SpokesNotifierProvider
    extends $NotifierProvider<SpokesNotifier, SpokesState> {
  SpokesNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'spokesProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$spokesNotifierHash();

  @$internal
  @override
  SpokesNotifier create() => SpokesNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(SpokesState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<SpokesState>(value),
    );
  }
}

String _$spokesNotifierHash() => r'spokes-placeholder-regenerate-with-build-runner';

abstract class _$SpokesNotifier extends $Notifier<SpokesState> {
  SpokesState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<SpokesState, SpokesState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<SpokesState, SpokesState>,
              SpokesState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
