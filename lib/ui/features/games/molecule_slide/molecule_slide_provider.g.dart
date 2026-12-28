// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'molecule_slide_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(MoleculeSlideNotifier)
final moleculeSlideProvider = MoleculeSlideNotifierProvider._();

final class MoleculeSlideNotifierProvider
    extends $NotifierProvider<MoleculeSlideNotifier, MoleculeSlideState> {
  MoleculeSlideNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'moleculeSlideProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$moleculeSlideNotifierHash();

  @$internal
  @override
  MoleculeSlideNotifier create() => MoleculeSlideNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(MoleculeSlideState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<MoleculeSlideState>(value),
    );
  }
}

String _$moleculeSlideNotifierHash() =>
    r'7f3e31f7872b2ef689442d7ebe93d31ebfc0d08e';

abstract class _$MoleculeSlideNotifier extends $Notifier<MoleculeSlideState> {
  MoleculeSlideState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<MoleculeSlideState, MoleculeSlideState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<MoleculeSlideState, MoleculeSlideState>,
              MoleculeSlideState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
