// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'salad_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(SaladNotifier)
final saladProvider = SaladNotifierProvider._();

final class SaladNotifierProvider
    extends $NotifierProvider<SaladNotifier, SaladState> {
  SaladNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'saladProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$saladNotifierHash();

  @$internal
  @override
  SaladNotifier create() => SaladNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(SaladState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<SaladState>(value),
    );
  }
}

String _$saladNotifierHash() => r'8e3905e54cdfdfffb5976f2d949c7f6665205513';

abstract class _$SaladNotifier extends $Notifier<SaladState> {
  SaladState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<SaladState, SaladState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<SaladState, SaladState>,
              SaladState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
