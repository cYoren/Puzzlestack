// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'subsets_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(SubsetsNotifier)
final subsetsProvider = SubsetsNotifierProvider._();

final class SubsetsNotifierProvider
    extends $NotifierProvider<SubsetsNotifier, SubsetsState> {
  SubsetsNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'subsetsProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$subsetsNotifierHash();

  @$internal
  @override
  SubsetsNotifier create() => SubsetsNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(SubsetsState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<SubsetsState>(value),
    );
  }
}

String _$subsetsNotifierHash() => r'd081882e27881d8cc48d445e946d957618da3b71';

abstract class _$SubsetsNotifier extends $Notifier<SubsetsState> {
  SubsetsState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<SubsetsState, SubsetsState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<SubsetsState, SubsetsState>,
              SubsetsState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
