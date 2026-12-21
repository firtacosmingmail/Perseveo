/// The curated project colours (docs/PROJECTS.md "Project colour").
///
/// Twelve bright, clearly different colours that read on the light and the
/// dark theme and as calendar block fills. Text on top uses [onColor]
/// (white or near-black, whichever contrasts more), so every swatch has
/// readable text.
///
/// Projects made before colours could be chosen have no stored colour:
/// [fallback] derives one from the id with the original hash over the
/// first ten swatches, so those projects keep exactly the colour they had.
library;

import 'dart:math' as math;

import 'package:flutter/painting.dart';

import '../models/project.dart';

/// One swatch of the palette.
class ProjectSwatch {
  final Color color;

  /// Short English name, for screen readers ("Grape").
  final String name;

  const ProjectSwatch(this.color, this.name);

  int get value => color.toARGB32();
}

abstract final class ProjectPalette {
  /// In picker order. The first ten are the colours projects had before
  /// they could be chosen, in the same order (see [fallback]): do not
  /// reorder or remove them.
  static const List<ProjectSwatch> swatches = [
    ProjectSwatch(Color(0xFF7C4DFF), 'Grape'),
    ProjectSwatch(Color(0xFFFF6B6B), 'Coral'),
    ProjectSwatch(Color(0xFF2EC4B6), 'Mint'),
    ProjectSwatch(Color(0xFFFF8C42), 'Tangerine'),
    ProjectSwatch(Color(0xFF4361EE), 'Ocean'),
    ProjectSwatch(Color(0xFFF15BB5), 'Bubblegum'),
    ProjectSwatch(Color(0xFF8AC926), 'Lime'),
    ProjectSwatch(Color(0xFF4CC9F0), 'Sky'),
    ProjectSwatch(Color(0xFFC77DFF), 'Lavender'),
    ProjectSwatch(Color(0xFFFFC93C), 'Sunshine'),
    ProjectSwatch(Color(0xFF13A07A), 'Emerald'),
    ProjectSwatch(Color(0xFF64748B), 'Slate'),
  ];

  /// How many swatches the id hash of [fallback] spreads over.
  static const int _legacyCount = 10;

  /// Near-black text for light swatches.
  static const Color darkText = Color(0xFF1B1B1F);

  /// The stable colour derived from a project id (same on every device),
  /// used when a project has no stored colour.
  static Color fallback(String projectId) {
    var h = 0;
    for (final c in projectId.codeUnits) {
      h = (h * 31 + c) & 0x7fffffff;
    }
    return swatches[h % _legacyCount].color;
  }

  /// The colour of [project]: the stored one, else [fallback].
  static Color of(Project project) => resolve(project.id, project.colorValue);

  /// The stored colour [colorValue] when set, else [fallback] of [projectId].
  static Color resolve(String projectId, int? colorValue) =>
      colorValue != null ? Color(colorValue) : fallback(projectId);

  /// White or near-black, whichever has the higher contrast on [background].
  static Color onColor(Color background) {
    final l = background.computeLuminance();
    final onWhite = 1.05 / (l + 0.05);
    final onDark = (l + 0.05) / (darkText.computeLuminance() + 0.05);
    return onWhite >= onDark ? const Color(0xFFFFFFFF) : darkText;
  }

  /// The contrast ratio (WCAG) between two colours, 1..21.
  static double contrast(Color a, Color b) {
    final la = a.computeLuminance();
    final lb = b.computeLuminance();
    return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
  }

  /// The swatch with this ARGB value, or `null` (a colour from elsewhere).
  static ProjectSwatch? swatchOf(int value) {
    for (final s in swatches) {
      if (s.value == value) return s;
    }
    return null;
  }

  /// The default colour of a new project: the first swatch no live project
  /// shows yet (stored or derived colour); when every swatch is taken, the
  /// first of the least used ones. [projects] may include deleted ones,
  /// which are ignored.
  static int nextDefault(Iterable<Project> projects) {
    final uses = <int, int>{for (final s in swatches) s.value: 0};
    for (final p in projects) {
      if (p.isDeleted) continue;
      final v = of(p).toARGB32();
      if (uses.containsKey(v)) uses[v] = uses[v]! + 1;
    }
    var best = swatches.first.value;
    var bestUses = uses[best]!;
    for (final s in swatches) {
      final n = uses[s.value]!;
      if (n < bestUses) {
        best = s.value;
        bestUses = n;
      }
    }
    return best;
  }
}
