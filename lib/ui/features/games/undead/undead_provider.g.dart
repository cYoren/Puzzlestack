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

String _$undeadNotifierHash() => r'fa76b67ff4e31da99b9e8e5c28edb05487aea858';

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
