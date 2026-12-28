// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'reconnect_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(ReconnectNotifier)
final reconnectProvider = ReconnectNotifierProvider._();

final class ReconnectNotifierProvider
    extends $NotifierProvider<ReconnectNotifier, ReconnectState> {
  ReconnectNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'reconnectProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$reconnectNotifierHash();

  @$internal
  @override
  ReconnectNotifier create() => ReconnectNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ReconnectState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<ReconnectState>(value),
    );
  }
}

String _$reconnectNotifierHash() => r'0000000000000000000000000000000000000000';

abstract class _$ReconnectNotifier extends $Notifier<ReconnectState> {
  ReconnectState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<ReconnectState, ReconnectState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<ReconnectState, ReconnectState>,
              ReconnectState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
