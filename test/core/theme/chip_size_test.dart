import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habit_quest/core/theme/app_theme.dart';

/// Selectable chips are the same size selected and unselected (the app
/// theme drops the checkmark), so lists of chips never jump.
void main() {
  Future<Size> chipSize(
    WidgetTester tester, {
    required ThemeData theme,
    required bool selected,
    required bool filter,
  }) async {
    const key = ValueKey('chip');
    const label = Text('⏱️  Shorter sessions');
    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        home: Scaffold(
          body: Center(
            child: filter
                ? FilterChip(
                    key: key,
                    label: label,
                    selected: selected,
                    onSelected: (_) {},
                  )
                : ChoiceChip(
                    key: key,
                    label: label,
                    selected: selected,
                    onSelected: (_) {},
                  ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return tester.getSize(find.byKey(key));
  }

  for (final (name, theme) in [
    ('light', AppTheme.light),
    ('dark', AppTheme.dark),
  ]) {
    for (final filter in [true, false]) {
      final kind = filter ? 'FilterChip' : 'ChoiceChip';
      testWidgets('$kind is the same size selected and unselected ($name)', (
        tester,
      ) async {
        final off = await chipSize(
          tester,
          theme: theme,
          selected: false,
          filter: filter,
        );
        final on = await chipSize(
          tester,
          theme: theme,
          selected: true,
          filter: filter,
        );
        expect(on, off);
        // No checkmark is drawn; selection shows as colour and border.
        expect(find.byIcon(Icons.check), findsNothing);
      });
    }
  }

  test('the theme shows selection without a checkmark', () {
    for (final theme in [AppTheme.light, AppTheme.dark]) {
      expect(theme.chipTheme.showCheckmark, isFalse);
      final side = theme.chipTheme.side! as WidgetStateBorderSide;
      final on = side.resolve({WidgetState.selected})!;
      final off = side.resolve({})!;
      expect(on.width, off.width);
      expect(on.color, isNot(off.color));
    }
  });
}
