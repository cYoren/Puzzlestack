// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'hex_match_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(HexMatchNotifier)
final hexMatchProvider = HexMatchNotifierProvider._();

final class HexMatchNotifierProvider
    extends $NotifierProvider<HexMatchNotifier, HexMatchState> {
  HexMatchNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'hexMatchProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$hexMatchNotifierHash();

  @$internal
  @override
  HexMatchNotifier create() => HexMatchNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(HexMatchState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<HexMatchState>(value),
    );
  }
}

String _$hexMatchNotifierHash() => r'77dd8187e897525db50f876b6ab536bfa97395c5';

abstract class _$HexMatchNotifier extends $Notifier<HexMatchState> {
  HexMatchState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<HexMatchState, HexMatchState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<HexMatchState, HexMatchState>,
              HexMatchState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
