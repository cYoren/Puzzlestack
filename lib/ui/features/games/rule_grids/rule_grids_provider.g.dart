// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'rule_grids_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(RuleGridsNotifier)
final ruleGridsProvider = RuleGridsNotifierProvider._();

final class RuleGridsNotifierProvider
    extends $NotifierProvider<RuleGridsNotifier, RuleGridsState> {
  RuleGridsNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'ruleGridsProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$ruleGridsNotifierHash();

  @$internal
  @override
  RuleGridsNotifier create() => RuleGridsNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(RuleGridsState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<RuleGridsState>(value),
    );
  }
}

String _$ruleGridsNotifierHash() => r'fa0dca384c508d7f7660733fa9ea689491cf7932';

abstract class _$RuleGridsNotifier extends $Notifier<RuleGridsState> {
  RuleGridsState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<RuleGridsState, RuleGridsState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<RuleGridsState, RuleGridsState>,
              RuleGridsState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
