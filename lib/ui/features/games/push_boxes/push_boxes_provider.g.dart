// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'push_boxes_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(PushBoxesNotifier)
final pushBoxesProvider = PushBoxesNotifierProvider._();

final class PushBoxesNotifierProvider
    extends $NotifierProvider<PushBoxesNotifier, PushBoxesState> {
  PushBoxesNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'pushBoxesProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$push_boxesNotifierHash();

  @$internal
  @override
  PushBoxesNotifier create() => PushBoxesNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(PushBoxesState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<PushBoxesState>(value),
    );
  }
}

String _$push_boxesNotifierHash() => r'push-boxes-placeholder-regenerate-with-build-runner';

abstract class _$PushBoxesNotifier extends $Notifier<PushBoxesState> {
  PushBoxesState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<PushBoxesState, PushBoxesState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<PushBoxesState, PushBoxesState>,
              PushBoxesState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
