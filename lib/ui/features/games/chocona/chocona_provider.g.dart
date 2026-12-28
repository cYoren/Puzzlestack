// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'chocona_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(ChoconaNotifier)
final choconaProvider = ChoconaNotifierProvider._();

final class ChoconaNotifierProvider
    extends $NotifierProvider<ChoconaNotifier, ChoconaState> {
  ChoconaNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'choconaProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$choconaNotifierHash();

  @$internal
  @override
  ChoconaNotifier create() => ChoconaNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ChoconaState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<ChoconaState>(value),
    );
  }
}

String _$choconaNotifierHash() => r'efe88154aed1cc2ed552af0173f24f36657813a1';

abstract class _$ChoconaNotifier extends $Notifier<ChoconaState> {
  ChoconaState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<ChoconaState, ChoconaState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<ChoconaState, ChoconaState>,
              ChoconaState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
