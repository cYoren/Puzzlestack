// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'suguru_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(SuguruNotifier)
final suguruProvider = SuguruNotifierProvider._();

final class SuguruNotifierProvider
    extends $NotifierProvider<SuguruNotifier, SuguruState> {
  SuguruNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'suguruProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$suguruNotifierHash();

  @$internal
  @override
  SuguruNotifier create() => SuguruNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(SuguruState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<SuguruState>(value),
    );
  }
}

String _$suguruNotifierHash() => r'382025982b37be7be3124079d9bdc5a1f6d53e95';

abstract class _$SuguruNotifier extends $Notifier<SuguruState> {
  SuguruState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<SuguruState, SuguruState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<SuguruState, SuguruState>,
              SuguruState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
