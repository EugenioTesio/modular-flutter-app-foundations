// Feature: Foundations, the design system, switchable_state, and equatable
// export no clashing names (contracts/public-surface.md, "Rules"). A clash
// would be an ambiguous_export compile error in this file, so compiling it is
// the check.
import 'package:flutter_test/flutter_test.dart';
import 'package:foundations/foundations.dart';

final class _SampleEntity extends Equatable {
  const _SampleEntity(this.id);

  final String id;

  @override
  List<Object?> get props => [id];
}

void main() {
  group('Given the single Foundations import', () {
    test('When one symbol from each delivered source is referenced, '
        'Then all four resolve through foundations.dart', () {
      // Given: one symbol from each source, all through foundations.dart.
      const endpoint = InterModuleEndpoint(url: '/accounts/v1/balance');
      final declaration = AppState<int>(() => 0, debugName: 'count');
      const entity = _SampleEntity('u-1');

      // When
      final resolved = (
        endpoint.url,
        DsSpacingStep.md,
        declaration.debugName,
        entity == const _SampleEntity('u-1'),
      );

      // Then
      expect(resolved, (
        '/accounts/v1/balance',
        DsSpacingStep.md,
        'count',
        true,
      ));
    });
  });
}
