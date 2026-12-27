// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'aqre_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(AqreNotifier)
final aqreProvider = AqreNotifierProvider._();

final class AqreNotifierProvider
    extends $NotifierProvider<AqreNotifier, AqreState> {
  AqreNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'aqreProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$aqreNotifierHash();

  @$internal
  @override
  AqreNotifier create() => AqreNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AqreState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AqreState>(value),
    );
  }
}

String _$aqreNotifierHash() => r'aqre-placeholder-regenerate-with-build-runner';

abstract class _$AqreNotifier extends $Notifier<AqreState> {
  AqreState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<AqreState, AqreState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<AqreState, AqreState>,
              AqreState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
