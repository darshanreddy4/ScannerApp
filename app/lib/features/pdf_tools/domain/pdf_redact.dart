import 'package:equatable/equatable.dart';

import '../../../core/error/result.dart';
import 'pdf_forms.dart' show FilledPdf;

/// An area to cover, as shares of the page (0 to 1) measured from the top left, painted in [color] (0xRRGGBB, black unless chosen).
class RedactBox extends Equatable {
  const RedactBox({required this.page, required this.left, required this.top, required this.right, required this.bottom, this.color = 0x000000});
  final int page;
  final double left;
  final double top;
  final double right;
  final double bottom;
  final int color;

  double get width => right - left;
  double get height => bottom - top;

  @override
  List<Object?> get props => [page, left, top, right, bottom, color];
}

abstract interface class PdfRedactService {
  /// Writes a new PDF in which every page is a picture and the [boxes] are painted solid, each in its own colour, before the file is made,
  /// so what was under them is not in the file at all.
  Future<Result<FilledPdf>> redact({required String sourcePath, required String outputPath, required List<RedactBox> boxes, bool highDetail = false});
}
