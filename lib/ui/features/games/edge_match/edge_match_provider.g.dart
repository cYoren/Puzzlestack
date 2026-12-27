// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'edge_match_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(EdgeMatchNotifier)
final edgeMatchProvider = EdgeMatchNotifierProvider._();

final class EdgeMatchNotifierProvider
    extends $NotifierProvider<EdgeMatchNotifier, EdgeMatchState> {
  EdgeMatchNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'edgeMatchProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$edgeMatchNotifierHash();

  @$internal
  @override
  EdgeMatchNotifier create() => EdgeMatchNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(EdgeMatchState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<EdgeMatchState>(value),
    );
  }
}

String _$edgeMatchNotifierHash() => r'ff92d2c1e8e2584f5128c8e0f2a81b781efcd96a';

abstract class _$EdgeMatchNotifier extends $Notifier<EdgeMatchState> {
  EdgeMatchState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<EdgeMatchState, EdgeMatchState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<EdgeMatchState, EdgeMatchState>,
              EdgeMatchState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
