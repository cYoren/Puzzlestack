// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'sudoku_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(SudokuNotifier)
final sudokuProvider = SudokuNotifierProvider._();

final class SudokuNotifierProvider
    extends $AsyncNotifierProvider<SudokuNotifier, SudokuState> {
  SudokuNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'sudokuProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$sudokuNotifierHash();

  @$internal
  @override
  SudokuNotifier create() => SudokuNotifier();
}

String _$sudokuNotifierHash() => r'f6f9746bf53d86baac18bfeaca198274a3cbbfdb';

abstract class _$SudokuNotifier extends $AsyncNotifier<SudokuState> {
  FutureOr<SudokuState> build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<AsyncValue<SudokuState>, SudokuState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<AsyncValue<SudokuState>, SudokuState>,
              AsyncValue<SudokuState>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
