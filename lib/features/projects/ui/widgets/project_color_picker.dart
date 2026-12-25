import 'package:flutter/material.dart';

import '../../domain/project_palette.dart';
import '../../models/project.dart';

/// "Name and colour" of a project (the project menu's edit action). Pops
/// `(name: <trimmed name>, color: <ARGB or null when not changed>)`, or
/// `null` when cancelled. Keeps the keys of the former rename dialog
/// (`text-dialog-field`, `text-dialog-ok`); the colour chips are
/// `project-edit-color-<index>`.
class ProjectEditDialog extends StatefulWidget {
  final Project project;

  const ProjectEditDialog({super.key, required this.project});

  @override
  State<ProjectEditDialog> createState() => _ProjectEditDialogState();
}

class _ProjectEditDialogState extends State<ProjectEditDialog> {
  late final _name = TextEditingController(text: widget.project.name);
  late final int _initialColor = ProjectPalette.of(widget.project).toARGB32();
  late int _color = _initialColor;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _submit() {
    final v = _name.text.trim();
    if (v.isEmpty) {
      setState(() => _error = 'Please type something');
      return;
    }
    Navigator.of(context).pop((
      name: v,
      color: _color == _initialColor && widget.project.colorValue == null
          ? null
          : _color,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AlertDialog(
      key: const ValueKey('project-edit-dialog'),
      title: const Text('Edit project'),
      scrollable: true,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            key: const ValueKey('text-dialog-field'),
            controller: _name,
            autofocus: true,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              labelText: 'Project name',
              errorText: _error,
            ),
            onSubmitted: (_) => _submit(),
          ),
          const SizedBox(height: 16),
          Text('Colour', style: theme.textTheme.titleSmall),
          const SizedBox(height: 8),
          ProjectColorPicker(
            keyPrefix: 'project-edit-color',
            selectedValue: _color,
            onSelected: (v) => setState(() => _color = v),
          ),
        ],
      ),
      actions: [
        TextButton(
          key: const ValueKey('text-dialog-cancel'),
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const ValueKey('text-dialog-ok'),
          onPressed: _submit,
          child: const Text('Save'),
        ),
      ],
    );
  }
}

/// The project colour choice: one chip per [ProjectPalette] swatch, with a
/// colour dot and its name. Uses the app's shared chip look (theme-level
/// [ChoiceChip]: no checkmark, the same size selected or not).
///
/// Each chip has the key `ValueKey('<keyPrefix>-<index>')`.
class ProjectColorPicker extends StatelessWidget {
  /// The selected ARGB value (`null` or a colour outside the palette: no
  /// chip is selected).
  final int? selectedValue;
  final ValueChanged<int> onSelected;
  final String keyPrefix;

  const ProjectColorPicker({
    super.key,
    required this.selectedValue,
    required this.onSelected,
    this.keyPrefix = 'project-color',
  });

  @override
  Widget build(BuildContext context) {
    final outline = Theme.of(context).colorScheme.outline;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final (i, s) in ProjectPalette.swatches.indexed)
          ChoiceChip(
            key: ValueKey('$keyPrefix-$i'),
            avatar: Container(
              width: 18,
              height: 18,
              decoration: BoxDecoration(
                color: s.color,
                shape: BoxShape.circle,
                border: Border.all(
                  color: outline.withValues(alpha: 0.35),
                ),
              ),
            ),
            label: Text(s.name),
            tooltip: '${s.name} colour',
            selected: s.value == selectedValue,
            onSelected: (_) => onSelected(s.value),
          ),
      ],
    );
  }
}
