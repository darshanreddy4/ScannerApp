import '../../../core/error/result.dart';

/// Colours a signature can be turned into.
enum InkColor {
  black('Black', 0xFF111111),
  blue('Blue', 0xFF1B3FA0),
  darkBlue('Dark blue', 0xFF0B1F5C);

  const InkColor(this.label, this.argb);
  final String label;
  final int argb;
}

/// A line drawn with a finger, in the pad's own units.
class Stroke {
  const Stroke(this.points);
  final List<({double x, double y})> points;
}

/// A transparent PNG of a signature, cut to the ink.
class SignaturePng {
  const SignaturePng({required this.path, required this.width, required this.height});
  final String path;
  final int width;
  final int height;

  double get aspect => width / height;
}

/// What a saved picture is for: a full signature, or the short initials put on every page.
enum SignatureKind {
  signature('Signature'),
  initials('Initials');

  const SignatureKind(this.label);
  final String label;
}

class SavedSignature {
  const SavedSignature({
    required this.id,
    required this.path,
    required this.width,
    required this.height,
    this.name = '',
    this.kind = SignatureKind.signature,
    this.isDefault = false,
  });
  final String id;
  final String path;
  final int width;
  final int height;

  /// The name the person gave it; empty until then.
  final String name;
  final SignatureKind kind;

  /// The one of its kind that is picked first when signing.
  final bool isDefault;

  double get aspect => width / height;

  SavedSignature copyWith({String? name, SignatureKind? kind, bool? isDefault}) => SavedSignature(
    id: id,
    path: path,
    width: width,
    height: height,
    name: name ?? this.name,
    kind: kind ?? this.kind,
    isDefault: isDefault ?? this.isDefault,
  );
}

abstract interface class SignatureStore {
  static const maxSaved = 20;

  /// In the order the person arranged them.
  Future<List<SavedSignature>> list();

  /// Keeps a copy of the PNG. Fails when [maxSaved] signatures are already kept. The first of its kind becomes the default.
  Future<Result<SavedSignature>> save(String pngPath, {SignatureKind kind = SignatureKind.signature, String name = ''});

  /// Changes the name (trimmed, at most 40 letters) and the kind.
  Future<void> update(String id, {String? name, SignatureKind? kind});

  /// Makes this the one picked first for its kind.
  Future<void> setDefault(String id);

  /// Puts the signature at [index] of the list.
  Future<void> move(String id, int index);

  /// Draws the signature again in another ink colour; it keeps its place, name and kind.
  Future<Result<SavedSignature>> recolor(String id, InkColor ink);

  /// A copy placed after the original. Fails when [maxSaved] are already kept.
  Future<Result<SavedSignature>> duplicate(String id);

  Future<void> delete(String id);

  /// Removes every saved signature.
  Future<void> deleteAll();
}

abstract interface class SignatureMaker {
  /// Draws the strokes with round pen tips and cuts the result to the ink.
  /// [padWidth] and [padHeight] are the size of the area the strokes were drawn in.
  Future<Result<SignaturePng>> fromStrokes({
    required List<Stroke> strokes,
    required double padWidth,
    required double padHeight,
    required double penWidth,
    required InkColor ink,
    required String outputPath,
  });

  /// Lifts dark ink off a photo of a signature on white paper. [sensitivity] from 0 (only the darkest ink) to 1 (also faint ink).
  /// A null [ink] keeps the colour of the pen in the photo.
  Future<Result<SignaturePng>> fromPhoto({required String sourcePath, required String outputPath, required double sensitivity, InkColor? ink});
}

/// Where a signature sits on a page, as shares of the page so it fits pages of any size.
class SignPlacement {
  const SignPlacement({this.centerX = 0.72, this.centerY = 0.85, this.width = 0.28});

  /// Middle of the signature as a share of the page width and height (0 to 1).
  final double centerX;
  final double centerY;

  /// Signature width as a share of the page width.
  final double width;

  static const minWidth = 0.08;
  static const maxWidth = 0.8;

  /// Keeps the signature on the page. [aspect] is signature width / height; [pageAspect] is page width / height.
  SignPlacement clamped({required double aspect, required double pageAspect}) {
    final w = width.clamp(minWidth, maxWidth);
    final h = w / aspect * pageAspect;
    final hh = h > 1 ? 1.0 : h;
    return SignPlacement(centerX: centerX.clamp(w / 2, 1 - w / 2), centerY: centerY.clamp(hh / 2, 1 - hh / 2), width: w);
  }

  SignPlacement copyWith({double? centerX, double? centerY, double? width}) =>
      SignPlacement(centerX: centerX ?? this.centerX, centerY: centerY ?? this.centerY, width: width ?? this.width);

  /// The signature of [width] (a share of the page width) standing in [corner], a small margin from the page edge.
  static SignPlacement inCorner(SignCorner corner, {required double width, required double aspect, required double pageAspect, double margin = 0.04}) {
    final w = width.clamp(minWidth, maxWidth);
    final h = (w / aspect * pageAspect).clamp(0.0, 1.0);
    final x = switch (corner) {
      SignCorner.topLeft || SignCorner.bottomLeft => margin + w / 2,
      SignCorner.topRight || SignCorner.bottomRight => 1 - margin - w / 2,
      SignCorner.middle => 0.5,
    };
    final y = switch (corner) {
      SignCorner.topLeft || SignCorner.topRight => margin + h / 2,
      SignCorner.bottomLeft || SignCorner.bottomRight => 1 - margin - h / 2,
      SignCorner.middle => 0.5,
    };
    return SignPlacement(centerX: x, centerY: y, width: w).clamped(aspect: aspect, pageAspect: pageAspect);
  }

  @override
  bool operator ==(Object other) => other is SignPlacement && other.centerX == centerX && other.centerY == centerY && other.width == width;

  @override
  int get hashCode => Object.hash(centerX, centerY, width);
}

/// Places a signature can be sent to with one tap.
enum SignCorner {
  topLeft('Top-left'),
  topRight('Top-right'),
  middle('Middle of page'),
  bottomLeft('Bottom-left'),
  bottomRight('Bottom-right');

  const SignCorner(this.label);
  final String label;
}

enum SignPages {
  thisPage('This page'),
  lastPage('Last page'),
  allPages('Every page'),
  chosen('Chosen pages');

  const SignPages(this.label);
  final String label;

  /// Zero-based pages that get the signature; [chosen] are the pages the person ticked.
  List<int> resolve({required int current, required int count, Set<int> chosen = const {}}) => switch (this) {
    SignPages.thisPage => [current.clamp(0, count - 1)],
    SignPages.lastPage => [count - 1],
    SignPages.allPages => [for (var i = 0; i < count; i++) i],
    SignPages.chosen => [
      for (var i = 0; i < count; i++)
        if (chosen.contains(i)) i,
    ],
  };
}

/// A document opened for signing: one picture per page.
class SignDocument {
  const SignDocument({required this.name, required this.pages, required this.sizes, required this.isPdf});
  final String name;
  final List<String> pages;

  /// Pixel size of every page as it is shown (width and height), same order as [pages].
  final List<({int width, int height})> sizes;
  final bool isPdf;

  double aspectOf(int page) => sizes[page].width / sizes[page].height;
}

class SignedFile {
  const SignedFile({required this.path, required this.name, required this.mimeType, required this.pages, required this.signedPages});
  final String path;
  final String name;
  final String mimeType;
  final int pages;
  final int signedPages;
}

abstract interface class DocumentSigner {
  /// Opens a PDF (one picture per page) or a photo.
  Future<Result<SignDocument>> open(String path);

  /// Puts the signature on the chosen pages and saves a PDF (or, for a photo, a JPG). A page in [placements] has its own place for
  /// the signature; the others use [placement]. A non-null [ink] draws the signature in that colour.
  Future<Result<SignedFile>> sign({
    required SignDocument document,
    required String signaturePath,
    required SignPlacement placement,
    required List<int> pages,
    required String outputDir,
    Map<int, SignPlacement> placements = const {},
    InkColor? ink,
    void Function(int done, int total)? onProgress,
  });
}
