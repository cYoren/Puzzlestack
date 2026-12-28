// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'cave_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(CaveNotifier)
final caveProvider = CaveNotifierProvider._();

final class CaveNotifierProvider
    extends $NotifierProvider<CaveNotifier, CaveState> {
  CaveNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'caveProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$caveNotifierHash();

  @$internal
  @override
  CaveNotifier create() => CaveNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(CaveState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<CaveState>(value),
    );
  }
}

String _$caveNotifierHash() => r'0000000000000000000000000000000000000000';

abstract class _$CaveNotifier extends $Notifier<CaveState> {
  CaveState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<CaveState, CaveState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<CaveState, CaveState>,
              CaveState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
