// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'undead_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(UndeadNotifier)
final undeadProvider = UndeadNotifierProvider._();

final class UndeadNotifierProvider
    extends $NotifierProvider<UndeadNotifier, UndeadState> {
  UndeadNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'undeadProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$undeadNotifierHash();

  @$internal
  @override
  UndeadNotifier create() => UndeadNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(UndeadState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<UndeadState>(value),
    );
  }
}

String _$undeadNotifierHash() => r'd37f43de94fc79fda192a72d41d0a6c39df7c0c2';

abstract class _$UndeadNotifier extends $Notifier<UndeadState> {
  UndeadState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<UndeadState, UndeadState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<UndeadState, UndeadState>,
              UndeadState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
