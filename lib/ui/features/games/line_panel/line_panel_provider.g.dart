// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'line_panel_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(LinePanelNotifier)
final linePanelProvider = LinePanelNotifierProvider._();

final class LinePanelNotifierProvider
    extends $NotifierProvider<LinePanelNotifier, LinePanelState> {
  LinePanelNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'linePanelProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$linePanelNotifierHash();

  @$internal
  @override
  LinePanelNotifier create() => LinePanelNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(LinePanelState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<LinePanelState>(value),
    );
  }
}

String _$linePanelNotifierHash() => r'0000000000000000000000000000000000000000';

abstract class _$LinePanelNotifier extends $Notifier<LinePanelState> {
  LinePanelState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<LinePanelState, LinePanelState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<LinePanelState, LinePanelState>,
              LinePanelState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
