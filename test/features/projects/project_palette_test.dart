import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habit_quest/core/theme/app_theme.dart';
import 'package:habit_quest/features/projects/data/project_repository.dart';
import 'package:habit_quest/features/projects/domain/project_palette.dart';
import 'package:habit_quest/features/projects/domain/project_service.dart';
import 'package:habit_quest/features/projects/models/clock_time.dart';
import 'package:habit_quest/features/projects/models/project.dart';
import 'package:habit_quest/features/projects/ui/widgets/project_widgets.dart';

import 'helpers.dart';

/// The colour every project had before colours could be chosen (the
/// former `projectColor`): kept as the fallback of projects without one.
Color legacyColor(String projectId) {
  const colors = [
    Color(0xFF7C4DFF),
    Color(0xFFFF6B6B),
    Color(0xFF2EC4B6),
    Color(0xFFFF8C42),
    Color(0xFF4361EE),
    Color(0xFFF15BB5),
    Color(0xFF8AC926),
    Color(0xFF4CC9F0),
    Color(0xFFC77DFF),
    Color(0xFFFFC93C),
  ];
  var h = 0;
  for (final c in projectId.codeUnits) {
    h = (h * 31 + c) & 0x7fffffff;
  }
  return colors[h % colors.length];
}

void main() {
  final values = [for (final s in ProjectPalette.swatches) s.value];

  group('palette', () {
    test('10–12 distinct opaque colours with names', () {
      expect(values.length, inInclusiveRange(10, 12));
      expect(values.toSet().length, values.length);
      for (final s in ProjectPalette.swatches) {
        expect(s.color.a, 1.0, reason: s.name);
        expect(s.name, isNotEmpty);
      }
    });

    test('text on every swatch is readable (≥ 3:1, large/bold text, and '
        'the better of white / near-black)', () {
      for (final s in ProjectPalette.swatches) {
        final on = ProjectPalette.onColor(s.color);
        final ratio = ProjectPalette.contrast(s.color, on);
        expect(ratio, greaterThanOrEqualTo(3.0), reason: s.name);
        final other = on == ProjectPalette.darkText
            ? const Color(0xFFFFFFFF)
            : ProjectPalette.darkText;
        expect(
          ratio,
          greaterThanOrEqualTo(ProjectPalette.contrast(s.color, other)),
          reason: s.name,
        );
      }
    });

    test('every swatch stands out from the light and the dark background '
        '(calendar fills, stripes)', () {
      final light = AppTheme.light.scaffoldBackgroundColor;
      final dark = AppTheme.dark.scaffoldBackgroundColor;
      for (final s in ProjectPalette.swatches) {
        final best = [
          ProjectPalette.contrast(s.color, light),
          ProjectPalette.contrast(s.color, dark),
        ];
        // Visible on both: never close to either background.
        expect(best.every((r) => r >= 1.4), isTrue, reason: '${s.name} $best');
      }
    });

    test('projects without a stored colour keep their former colour', () {
      for (final id in ['p1', 'p2', 'abc', '7b0e1c2d-3e4f-4a5b-8c6d']) {
        expect(ProjectPalette.fallback(id), legacyColor(id), reason: id);
        expect(projectColor(id), legacyColor(id));
        expect(ProjectPalette.of(project(id)), legacyColor(id));
      }
    });

    test('a stored colour wins over the derived one', () {
      final p = project('p1').copyWith(colorValue: 0xFF64748B);
      expect(ProjectPalette.of(p), const Color(0xFF64748B));
      expect(projectColor('p1', 0xFF64748B), const Color(0xFF64748B));
    });
  });

  group('default colour of a new project', () {
    Project coloured(String id, int v) =>
        project(id).copyWith(colorValue: v);

    test('the first swatch when there is no project', () {
      expect(ProjectPalette.nextDefault(const []), values.first);
    });

    test('the next unused swatch, counting derived colours too', () {
      expect(
        ProjectPalette.nextDefault([
          coloured('a', values[0]),
          coloured('b', values[1]),
        ]),
        values[2],
      );
      // A project without a stored colour uses its derived one.
      final legacy = project('p1');
      final derived = legacyColor('p1').toARGB32();
      final next = ProjectPalette.nextDefault([legacy]);
      expect(next, isNot(derived));
      expect(next, values.firstWhere((v) => v != derived));
    });

    test('deleted projects free their colour', () {
      final gone = coloured('a', values[0]).copyWith(
        deletedAt: () => DateTime.utc(2026, 1, 2),
      );
      expect(ProjectPalette.nextDefault([gone]), values[0]);
    });

    test('all used: the first of the least used', () {
      final all = [
        for (final (i, v) in values.indexed) coloured('p$i', v),
        coloured('x', values[0]),
      ];
      expect(ProjectPalette.nextDefault(all), values[1]);
    });

    test('ProjectService gives each new project the next unused colour; '
        'an explicit colour is kept', () async {
      final service = ProjectService(
        InMemoryProjectRepository(),
        now: () => DateTime(2026, 11, 18, 9),
      );
      final a = await service.createProject(name: 'A');
      final b = await service.createProject(name: 'B');
      expect(a.colorValue, values[0]);
      expect(b.colorValue, values[1]);
      final c = await service.createProject(name: 'C', colorValue: values[7]);
      expect(c.colorValue, values[7]);
      expect(service.nextProjectColor(), values[2]);
      final wizard = await service.createPlanFromWizard(
        projectName: 'W',
        goalTitle: 'Goal',
        deadline: DateTime(2026, 12, 1),
        timeBlocks: [
          (
            start: const ClockTime(9, 0),
            end: const ClockTime(10, 0),
            weekdays: {1},
          ),
        ],
      );
      expect(wizard.project.colorValue, values[2]);
    });

    test('setProjectColor saves the colour and leaves the rest', () async {
      final service = ProjectService(
        InMemoryProjectRepository(),
        now: () => DateTime(2026, 11, 18, 9),
      );
      final a = await service.createProject(name: 'A');
      final changed = await service.setProjectColor(a.id, values[11]);
      expect(changed.colorValue, values[11]);
      expect(changed.name, 'A');
      expect(service.data.project(a.id)!.colorValue, values[11]);
      expect(changed.updatedAt.isAfter(a.updatedAt), isTrue);
    });
  });

  group('Project JSON', () {
    test('the colour round-trips as "color"; absent when none', () {
      final p = project('p1').copyWith(colorValue: 0xFF13A07A);
      expect(p.toJson()['color'], 0xFF13A07A);
      expect(Project.fromJson(p.toJson()), p);
      final legacy = project('p1');
      expect(legacy.toJson().containsKey('color'), isFalse);
      expect(Project.fromJson(legacy.toJson()).colorValue, isNull);
      expect(p == legacy, isFalse);
    });
  });

  group('project theme', () {
    for (final base in [AppTheme.light, AppTheme.dark]) {
      test('${base.brightness.name}: primary follows the project colour, '
          'text on it stays readable', () {
        for (final s in ProjectPalette.swatches) {
          final t = projectTheme(base, s.color);
          final scheme = t.colorScheme;
          expect(scheme.primary, isNot(base.colorScheme.primary),
              reason: s.name);
          expect(
            ProjectPalette.contrast(scheme.primary, scheme.onPrimary),
            greaterThanOrEqualTo(3.0),
            reason: s.name,
          );
          expect(
            ProjectPalette.contrast(
              scheme.primaryContainer,
              scheme.onPrimaryContainer,
            ),
            greaterThanOrEqualTo(4.5),
            reason: s.name,
          );
          final bar = t.appBarTheme.backgroundColor!;
          expect(bar, projectHeaderTint(base, s.color));
          expect(
            ProjectPalette.contrast(bar, base.colorScheme.onSurface),
            greaterThanOrEqualTo(4.5),
            reason: s.name,
          );
          // Surfaces stay the app's.
          expect(scheme.surface, base.colorScheme.surface);
        }
      });
    }
  });
}
