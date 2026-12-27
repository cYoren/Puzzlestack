// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'stick_counts_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(StickCountsNotifier)
final stickCountsProvider = StickCountsNotifierProvider._();

final class StickCountsNotifierProvider
    extends $NotifierProvider<StickCountsNotifier, StickCountsState> {
  StickCountsNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'stickCountsProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$stickCountsNotifierHash();

  @$internal
  @override
  StickCountsNotifier create() => StickCountsNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(StickCountsState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<StickCountsState>(value),
    );
  }
}

String _$stickCountsNotifierHash() => r'0000000000000000000000000000000000000000';

abstract class _$StickCountsNotifier extends $Notifier<StickCountsState> {
  StickCountsState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<StickCountsState, StickCountsState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<StickCountsState, StickCountsState>,
              StickCountsState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
