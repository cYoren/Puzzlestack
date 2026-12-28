// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'mate_in_one_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(MateInOneNotifier)
final mateInOneProvider = MateInOneNotifierProvider._();

final class MateInOneNotifierProvider
    extends $NotifierProvider<MateInOneNotifier, MateInOneState> {
  MateInOneNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'mateInOneProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$mateInOneNotifierHash();

  @$internal
  @override
  MateInOneNotifier create() => MateInOneNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(MateInOneState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<MateInOneState>(value),
    );
  }
}

String _$mateInOneNotifierHash() => r'667c38e69022edfed7d9866c8c24d01d15af08dd';

abstract class _$MateInOneNotifier extends $Notifier<MateInOneState> {
  MateInOneState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<MateInOneState, MateInOneState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<MateInOneState, MateInOneState>,
              MateInOneState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
