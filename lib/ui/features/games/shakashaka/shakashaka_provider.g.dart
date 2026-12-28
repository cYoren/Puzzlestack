// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'shakashaka_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(ShakashakaNotifier)
final shakashakaProvider = ShakashakaNotifierProvider._();

final class ShakashakaNotifierProvider
    extends $NotifierProvider<ShakashakaNotifier, ShakashakaState> {
  ShakashakaNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'shakashakaProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$shakashakaNotifierHash();

  @$internal
  @override
  ShakashakaNotifier create() => ShakashakaNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ShakashakaState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<ShakashakaState>(value),
    );
  }
}

String _$shakashakaNotifierHash() =>
    r'40668a926e26ce279db9fedf69d819db44d03ec6';

abstract class _$ShakashakaNotifier extends $Notifier<ShakashakaState> {
  ShakashakaState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<ShakashakaState, ShakashakaState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<ShakashakaState, ShakashakaState>,
              ShakashakaState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
