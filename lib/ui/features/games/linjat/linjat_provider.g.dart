// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'linjat_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(LinjatNotifier)
final linjatProvider = LinjatNotifierProvider._();

final class LinjatNotifierProvider
    extends $NotifierProvider<LinjatNotifier, LinjatState> {
  LinjatNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'linjatProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$linjatNotifierHash();

  @$internal
  @override
  LinjatNotifier create() => LinjatNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(LinjatState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<LinjatState>(value),
    );
  }
}

String _$linjatNotifierHash() => r'09bd22f1a0fef461257cb1ad588399f614d43d99';

abstract class _$LinjatNotifier extends $Notifier<LinjatState> {
  LinjatState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<LinjatState, LinjatState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<LinjatState, LinjatState>,
              LinjatState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
