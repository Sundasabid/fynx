import 'package:flutter/material.dart';

import '../../../../core/utils/export_service.dart';
import '../../../../core/widgets/penny_segmented_control.dart';

/// CSV/PDF toggle — a thin wrapper around the existing 2-option
/// `PennySegmentedControl` so this screen doesn't invent its own toggle
/// style.
class ExportFormatSelector extends StatelessWidget {
  final ExportFileFormat value;
  final ValueChanged<ExportFileFormat> onChanged;

  const ExportFormatSelector({
    super.key,
    required this.value,
    required this.onChanged,
  });

  static const _csvLabel = 'CSV';
  static const _pdfLabel = 'PDF';

  @override
  Widget build(BuildContext context) {
    return PennySegmentedControl(
      items: const [_csvLabel, _pdfLabel],
      value: value == ExportFileFormat.csv ? _csvLabel : _pdfLabel,
      onChanged: (label) => onChanged(
        label == _csvLabel ? ExportFileFormat.csv : ExportFileFormat.pdf,
      ),
    );
  }
}
