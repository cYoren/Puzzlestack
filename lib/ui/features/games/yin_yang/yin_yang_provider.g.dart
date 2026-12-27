// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'yin_yang_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(YinYangNotifier)
final yinYangProvider = YinYangNotifierProvider._();

final class YinYangNotifierProvider
    extends $NotifierProvider<YinYangNotifier, YinYangState> {
  YinYangNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'yinYangProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$yinYangNotifierHash();

  @$internal
  @override
  YinYangNotifier create() => YinYangNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(YinYangState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<YinYangState>(value),
    );
  }
}

String _$yinYangNotifierHash() => r'efe88154aed1cc2ed552af0173f24f36657813a1';

abstract class _$YinYangNotifier extends $Notifier<YinYangState> {
  YinYangState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<YinYangState, YinYangState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<YinYangState, YinYangState>,
              YinYangState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
