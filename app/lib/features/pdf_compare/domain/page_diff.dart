import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;

import 'text_compare.dart' show TextRect;

/// Where two renderings of a page differ.
class PageVisualDiff {
  const PageVisualDiff({required this.regions, required this.similarity, this.sizeChanged = false});

  /// Boxes as shares of the page around what looks different.
  final List<TextRect> regions;

  /// 1 for pages that look the same, lower the more of the page differs.
  final double similarity;

  /// The two pages are not the same shape.
  final bool sizeChanged;

  bool get same => regions.isEmpty && !sizeChanged;
}

/// Compares two pictures of a page: both are brought to the same small size and compared block by block, and neighbouring blocks that
/// differ make one box. Small shifts of anti-aliasing do not count; a new word, a moved line or a different picture do.
PageVisualDiff diffPageImages(Uint8List a, Uint8List b, {int width = 360, int block = 9, int maxRegions = 12}) {
  final ia = img.decodeImage(a), ib = img.decodeImage(b);
  if (ia == null || ib == null) return const PageVisualDiff(regions: [], similarity: 1);
  final sizeChanged = (ia.width / ia.height - ib.width / ib.height).abs() > 0.02;
  // Pages of another shape do not line up, so laying one over the other would mark the whole page: only the words are compared then.
  if (sizeChanged) return const PageVisualDiff(regions: [], similarity: 1, sizeChanged: true);
  final height = math.max(block * 2, (width * ib.height / ib.width).round());
  final sa = img.copyResize(ia, width: width, height: height, interpolation: img.Interpolation.average);
  final sb = img.copyResize(ib, width: width, height: height, interpolation: img.Interpolation.average);

  final la = _luma(sa), lb = _luma(sb);
  // Text drawn a pixel or two off (another program saved the file) must not count: a pixel differs only when nothing close by in the
  // other page looks like it.
  final (minA, maxA) = _spread(la, width, height);
  final (minB, maxB) = _spread(lb, width, height);

  final cols = (width / block).ceil(), rows = (height / block).ceil();
  final changed = List<bool>.filled(cols * rows, false);
  var count = 0;
  for (var cy = 0; cy < rows; cy++) {
    for (var cx = 0; cx < cols; cx++) {
      var strong = 0;
      final x1 = math.min(width, (cx + 1) * block), y1 = math.min(height, (cy + 1) * block);
      for (var y = cy * block; y < y1; y++) {
        for (var x = cx * block; x < x1; x++) {
          final i = y * width + x;
          const margin = 60;
          if (la[i] < minB[i] - margin || la[i] > maxB[i] + margin || lb[i] < minA[i] - margin || lb[i] > maxA[i] + margin) strong++;
        }
      }
      if (strong >= math.max(3, (block * block * 0.04).round())) {
        changed[cy * cols + cx] = true;
        count++;
      }
    }
  }

  // Blocks that touch (also at the corners) belong to one box.
  final seen = List<bool>.filled(cols * rows, false);
  final regions = <TextRect>[];
  for (var start = 0; start < changed.length; start++) {
    if (!changed[start] || seen[start]) continue;
    var minX = cols, minY = rows, maxX = 0, maxY = 0;
    final stack = [start];
    seen[start] = true;
    while (stack.isNotEmpty) {
      final at = stack.removeLast();
      final x = at % cols, y = at ~/ cols;
      minX = math.min(minX, x);
      maxX = math.max(maxX, x);
      minY = math.min(minY, y);
      maxY = math.max(maxY, y);
      for (var dy = -1; dy <= 1; dy++) {
        for (var dx = -1; dx <= 1; dx++) {
          final nx = x + dx, ny = y + dy;
          if (nx < 0 || ny < 0 || nx >= cols || ny >= rows) continue;
          final n = ny * cols + nx;
          if (changed[n] && !seen[n]) {
            seen[n] = true;
            stack.add(n);
          }
        }
      }
    }
    regions.add(
      TextRect(
        math.max(0, (minX * block - block / 2) / width),
        math.max(0, (minY * block - block / 2) / height),
        math.min(1, ((maxX + 1) * block + block / 2) / width),
        math.min(1, ((maxY + 1) * block + block / 2) / height),
      ),
    );
  }
  // Too many scattered boxes help nobody: keep the biggest.
  if (regions.length > maxRegions) {
    regions.sort((p, q) => (q.width * q.height).compareTo(p.width * p.height));
    regions.removeRange(maxRegions, regions.length);
  }
  return PageVisualDiff(regions: regions, similarity: 1 - count / (cols * rows), sizeChanged: sizeChanged);
}

Float32List _luma(img.Image image) {
  final out = Float32List(image.width * image.height);
  var i = 0;
  for (final p in image) {
    out[i++] = 0.299 * p.r + 0.587 * p.g + 0.114 * p.b;
  }
  return out;
}

/// The darkest and the lightest value within [reach] pixels of each pixel.
(Float32List, Float32List) _spread(Float32List v, int w, int h, {int reach = 2}) {
  final lo = Float32List.fromList(v), hi = Float32List.fromList(v);
  final tl = Float32List(v.length), th = Float32List(v.length);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      var mn = double.infinity, mx = -double.infinity;
      for (var d = -reach; d <= reach; d++) {
        final nx = x + d;
        if (nx < 0 || nx >= w) continue;
        final p = v[y * w + nx];
        if (p < mn) mn = p;
        if (p > mx) mx = p;
      }
      tl[y * w + x] = mn;
      th[y * w + x] = mx;
    }
  }
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      var mn = double.infinity, mx = -double.infinity;
      for (var d = -reach; d <= reach; d++) {
        final ny = y + d;
        if (ny < 0 || ny >= h) continue;
        if (tl[ny * w + x] < mn) mn = tl[ny * w + x];
        if (th[ny * w + x] > mx) mx = th[ny * w + x];
      }
      lo[y * w + x] = mn;
      hi[y * w + x] = mx;
    }
  }
  return (lo, hi);
}
