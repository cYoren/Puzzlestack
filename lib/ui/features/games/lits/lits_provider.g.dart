// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'lits_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(LitsNotifier)
final litsProvider = LitsNotifierProvider._();

final class LitsNotifierProvider
    extends $NotifierProvider<LitsNotifier, LitsState> {
  LitsNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'litsProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$litsNotifierHash();

  @$internal
  @override
  LitsNotifier create() => LitsNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(LitsState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<LitsState>(value),
    );
  }
}

String _$litsNotifierHash() => r'565f49278e093814108c7ab7e7812606294e5101';

abstract class _$LitsNotifier extends $Notifier<LitsState> {
  LitsState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<LitsState, LitsState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<LitsState, LitsState>,
              LitsState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
