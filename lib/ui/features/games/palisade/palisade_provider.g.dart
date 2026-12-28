// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'palisade_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(PalisadeNotifier)
final palisadeProvider = PalisadeNotifierProvider._();

final class PalisadeNotifierProvider
    extends $NotifierProvider<PalisadeNotifier, PalisadeState> {
  PalisadeNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'palisadeProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$palisadeNotifierHash();

  @$internal
  @override
  PalisadeNotifier create() => PalisadeNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(PalisadeState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<PalisadeState>(value),
    );
  }
}

String _$palisadeNotifierHash() => r'9fdd51a1f6425ef38c30438bd82a3c700ec7ef74';

abstract class _$PalisadeNotifier extends $Notifier<PalisadeState> {
  PalisadeState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<PalisadeState, PalisadeState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<PalisadeState, PalisadeState>,
              PalisadeState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
