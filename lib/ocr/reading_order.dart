import 'dart:math';

import '../models/detection.dart';

/// Reading order processor based on NDL's block_xy_cut algorithm.
///
/// Reference: https://github.com/ndl-lab/ndlkotenocr-lite/blob/master/src/reading_order/xy_cut/block_xy_cut.py
///
/// Exact port of the iOS ReadingOrderProcessor.
class ReadingOrderProcessor {
  /// Process detections and return them sorted in reading order.
  List<Detection> process(
      List<Detection> detections, int imageWidth, int imageHeight) {
    if (detections.isEmpty) return [];

    final bboxes = detections
        .map((d) => [
              d.box[0].toDouble(),
              d.box[1].toDouble(),
              d.box[2].toDouble(),
              d.box[3].toDouble(),
            ])
        .toList();
    final ranks = _solve(bboxes);

    // Sort detections by rank
    final indexed =
        List.generate(detections.length, (i) => MapEntry(ranks[i], i));
    indexed.sort((a, b) => a.key.compareTo(b.key));
    return indexed.map((e) => detections[e.value]).toList();
  }

  // ---------------------------------------------------------------------------
  // Block Node (partition tree)
  // ---------------------------------------------------------------------------

  // ---------------------------------------------------------------------------
  // Solve (main entry point)
  // ---------------------------------------------------------------------------

  List<int> _solve(List<List<double>> bboxes) {
    final n = bboxes.length;
    if (n == 0) return [];

    final grid = (100.0 * sqrt(n.toDouble())).toInt();

    // Normalize bboxes to grid coordinates
    final norm = bboxes.map((b) => List<double>.from(b)).toList();
    _normalizeBboxes(norm, grid);
    final intBoxes =
        norm.map((b) => b.map((v) => max(0, v.toInt())).toList()).toList();

    // Create mesh table
    final table = _makeMeshTable(intBoxes);
    final h = table.length;
    final w = h > 0 ? table[0].length : 0;
    if (w <= 0 || h <= 0) return List.generate(n, (i) => i);

    // Build partition tree
    final root = _BlockNode(x0: 0, y0: 0, x1: w, y1: h);
    _blockXYCut(table, root);

    // Assign each bbox to the best-matching leaf node
    _assignBboxToNode(root, intBoxes);

    // Sort nodes (determines reading order per subtree)
    _sortNodes(root, intBoxes);

    // Extract ranking via depth-first traversal
    final ranks = List<int>.filled(n, -1);
    _getRanking(root, ranks, 0);

    // Handle any unassigned boxes (rank == -1)
    var maxRank = ranks.reduce(max);
    for (int i = 0; i < n; i++) {
      if (ranks[i] < 0) {
        maxRank += 1;
        ranks[i] = maxRank;
      }
    }

    return ranks;
  }

  // ---------------------------------------------------------------------------
  // Normalize bboxes to grid coordinates
  // ---------------------------------------------------------------------------

  void _normalizeBboxes(List<List<double>> bboxes, int grid) {
    for (int i = 0; i < bboxes.length; i++) {
      if (bboxes[i][0] > bboxes[i][2]) bboxes[i][2] = bboxes[i][0];
      if (bboxes[i][1] > bboxes[i][3]) bboxes[i][3] = bboxes[i][1];
    }

    final xMin = bboxes.map((b) => b[0]).reduce(min);
    final yMin = bboxes.map((b) => b[1]).reduce(min);
    final wPage = bboxes.map((b) => b[2]).reduce(max) - xMin;
    final hPage = bboxes.map((b) => b[3]).reduce(max) - yMin;
    if (wPage <= 0 || hPage <= 0) return;

    final xGrid =
        wPage < hPage ? grid.toDouble() : grid.toDouble() * (wPage / hPage);
    final yGrid =
        hPage < wPage ? grid.toDouble() : grid.toDouble() * (hPage / wPage);

    for (int i = 0; i < bboxes.length; i++) {
      bboxes[i][0] =
          max(0, ((bboxes[i][0] - xMin) * xGrid / wPage).floorToDouble());
      bboxes[i][1] =
          max(0, ((bboxes[i][1] - yMin) * yGrid / hPage).floorToDouble());
      bboxes[i][2] =
          max(0, ((bboxes[i][2] - xMin) * xGrid / wPage).floorToDouble());
      bboxes[i][3] =
          max(0, ((bboxes[i][3] - yMin) * yGrid / hPage).floorToDouble());
    }
  }

  // ---------------------------------------------------------------------------
  // Mesh table
  // ---------------------------------------------------------------------------

  List<List<int>> _makeMeshTable(List<List<int>> bboxes) {
    final xGrid = bboxes.map((b) => b[2]).reduce(max) + 1;
    final yGrid = bboxes.map((b) => b[3]).reduce(max) + 1;

    final table = List.generate(yGrid, (_) => List<int>.filled(xGrid, 0));
    for (final bbox in bboxes) {
      for (int y = bbox[1]; y < min(bbox[3], yGrid); y++) {
        for (int x = bbox[0]; x < min(bbox[2], xGrid); x++) {
          table[y][x] = 1;
        }
      }
    }
    return table;
  }

  // ---------------------------------------------------------------------------
  // Histogram
  // ---------------------------------------------------------------------------

  ({List<int> xHist, List<int> yHist}) _calcHist(
      List<List<int>> table, int x0, int y0, int x1, int y1) {
    final w = x1 - x0;
    final h = y1 - y0;
    final xHist = List<int>.filled(w, 0);
    final yHist = List<int>.filled(h, 0);

    for (int y = y0; y < y1; y++) {
      for (int x = x0; x < x1; x++) {
        final v = table[y][x];
        xHist[x - x0] += v;
        yHist[y - y0] += v;
      }
    }
    return (xHist: xHist, yHist: yHist);
  }

  /// Find the longest run of minimum values in the histogram.
  /// Returns (start, end, val) where val = -minVal/maxVal (closer to 0 = better gap).
  ({int start, int end, double val}) _calcMinSpan(List<int> hist) {
    if (hist.length <= 1) {
      return (start: 0, end: max(1, hist.length), val: 0.0);
    }

    final minVal = hist.reduce(min);
    final maxVal = hist.reduce(max);

    // Find consecutive runs of minimum value
    final runs = <({int start, int end})>[];
    var inRun = false;
    var runStart = 0;
    for (int i = 0; i < hist.length; i++) {
      if (hist[i] == minVal) {
        if (!inRun) {
          runStart = i;
          inRun = true;
        }
      } else {
        if (inRun) {
          runs.add((start: runStart, end: i));
          inRun = false;
        }
      }
    }
    if (inRun) {
      runs.add((start: runStart, end: hist.length));
    }

    if (runs.isEmpty) {
      return (start: 0, end: hist.length, val: 0.0);
    }

    // Find longest run
    var best = runs[0];
    for (int i = 1; i < runs.length; i++) {
      if ((runs[i].end - runs[i].start) > (best.end - best.start)) {
        best = runs[i];
      }
    }

    final val = maxVal > 0 ? -minVal.toDouble() / maxVal.toDouble() : 0.0;
    return (start: best.start, end: best.end, val: val);
  }

  // ---------------------------------------------------------------------------
  // Recursive XY-Cut
  // ---------------------------------------------------------------------------

  void _blockXYCut(List<List<int>> table, _BlockNode node) {
    final x0 = node.x0;
    final y0 = node.y0;
    final x1 = node.x1;
    final y1 = node.y1;
    if (x1 <= x0 || y1 <= y0) return;

    final hist = _calcHist(table, x0, y0, x1, y1);

    final xSpan = _calcMinSpan(hist.xHist);
    final ySpan = _calcMinSpan(hist.yHist);
    final xBeg = xSpan.start + x0;
    final xEnd = xSpan.end + x0;
    final yBeg = ySpan.start + y0;
    final yEnd = ySpan.end + y0;
    final xVal = xSpan.val;
    final yVal = ySpan.val;

    // No split possible
    if (x0 == xBeg && x1 == xEnd && y0 == yBeg && y1 == yEnd) return;

    if (yVal < xVal) {
      _splitX(node, table, xBeg, xEnd);
    } else if (xVal < yVal) {
      _splitY(node, table, yBeg, yEnd);
    } else if ((xEnd - xBeg) < (yEnd - yBeg)) {
      _splitY(node, table, yBeg, yEnd);
    } else {
      _splitX(node, table, xBeg, xEnd);
    }
  }

  // ---------------------------------------------------------------------------
  // Split helpers (3-way split)
  // ---------------------------------------------------------------------------

  void _splitX(_BlockNode parent, List<List<int>> table, int xBeg, int xEnd) {
    // addChild(x0: nil, y0: nil, x1: xBeg, y1: nil)
    _addChild(parent, table,
        x0: null, y0: null, x1: xBeg, y1: null);
    // addChild(x0: xBeg, y0: nil, x1: xEnd, y1: nil)
    _addChild(parent, table,
        x0: xBeg, y0: null, x1: xEnd, y1: null);
    // addChild(x0: xEnd, y0: nil, x1: nil, y1: nil)
    _addChild(parent, table,
        x0: xEnd, y0: null, x1: null, y1: null);
  }

  void _splitY(_BlockNode parent, List<List<int>> table, int yBeg, int yEnd) {
    // addChild(x0: nil, y0: nil, x1: nil, y1: yBeg)
    _addChild(parent, table,
        x0: null, y0: null, x1: null, y1: yBeg);
    // addChild(x0: nil, y0: yBeg, x1: nil, y1: yEnd)
    _addChild(parent, table,
        x0: null, y0: yBeg, x1: null, y1: yEnd);
    // addChild(x0: nil, y0: yEnd, x1: nil, y1: nil)
    _addChild(parent, table,
        x0: null, y0: yEnd, x1: null, y1: null);
  }

  void _addChild(
    _BlockNode parent,
    List<List<int>> table, {
    int? x0,
    int? y0,
    int? x1,
    int? y1,
  }) {
    final cx0 = x0 ?? parent.x0;
    final cy0 = y0 ?? parent.y0;
    final cx1 = x1 ?? parent.x1;
    final cy1 = y1 ?? parent.y1;

    if (cx0 >= cx1 || cy0 >= cy1) return;
    if (cx0 == parent.x0 &&
        cy0 == parent.y0 &&
        cx1 == parent.x1 &&
        cy1 == parent.y1) return;

    final child = _BlockNode(x0: cx0, y0: cy0, x1: cx1, y1: cy1);
    parent.children.add(child);
    _blockXYCut(table, child);
  }

  // ---------------------------------------------------------------------------
  // Assign bboxes to leaf nodes by IoU
  // ---------------------------------------------------------------------------

  void _assignBboxToNode(_BlockNode root, List<List<int>> bboxes) {
    final leaves = <_BlockNode>[];
    _collectLeaves(root, leaves);
    if (leaves.isEmpty) return;

    final leafBoxes =
        leaves.map((l) => [l.x0, l.y0, l.x1, l.y1]).toList();

    for (int i = 0; i < bboxes.length; i++) {
      var bestIdx = 0;
      var bestIoU = double.negativeInfinity;
      for (int j = 0; j < leafBoxes.length; j++) {
        final iou = _calcIoU(bboxes[i], leafBoxes[j]);
        if (iou > bestIoU) {
          bestIoU = iou;
          bestIdx = j;
        }
      }
      leaves[bestIdx].lineIdx.add(i);
    }
  }

  void _collectLeaves(_BlockNode node, List<_BlockNode> leaves) {
    if (node.children.isEmpty) {
      leaves.add(node);
    } else {
      for (final child in node.children) {
        _collectLeaves(child, leaves);
      }
    }
  }

  double _calcIoU(List<int> a, List<int> b) {
    final ix0 = max(a[0], b[0]);
    final iy0 = max(a[1], b[1]);
    final ix1 = min(a[2], b[2]);
    final iy1 = min(a[3], b[3]);

    final inter = max(0, ix1 - ix0).toDouble() * max(0, iy1 - iy0).toDouble();
    if (inter == 0) return 0;

    final aArea = (a[2] - a[0]).toDouble() * (a[3] - a[1]).toDouble();
    final bArea = (b[2] - b[0]).toDouble() * (b[3] - b[1]).toDouble();
    final union = aArea + bArea - inter;
    return union > 0 ? inter / union : 0;
  }

  // ---------------------------------------------------------------------------
  // Sort nodes (determine reading order per subtree)
  // ---------------------------------------------------------------------------

  ({int numLines, int numVertical}) _sortNodes(
      _BlockNode node, List<List<int>> bboxes) {
    if (node.lineIdx.isNotEmpty) {
      // Leaf node: count vertical lines and sort
      var numVert = 0;
      for (final i in node.lineIdx) {
        final w = bboxes[i][2] - bboxes[i][0];
        final h = bboxes[i][3] - bboxes[i][1];
        if (w < h) numVert += 1;
      }
      node.numLines = node.lineIdx.length;
      node.numVerticalLines = numVert;

      if (node.numLines > 1) {
        if (node.isVertical) {
          // Vertical: right-to-left (descending x0), then top-to-bottom (ascending y0)
          node.lineIdx.sort((a, b) {
            final ax = bboxes[a][0];
            final bx = bboxes[b][0];
            if (ax != bx) return bx.compareTo(ax); // descending x0
            return bboxes[a][1].compareTo(bboxes[b][1]); // ascending y0
          });
        } else {
          // Horizontal: top-to-bottom (ascending y0), then left-to-right (ascending x0)
          node.lineIdx.sort((a, b) {
            final ay = bboxes[a][1];
            final by = bboxes[b][1];
            if (ay != by) return ay.compareTo(by); // ascending y0
            return bboxes[a][0].compareTo(bboxes[b][0]); // ascending x0
          });
        }
      }
    } else {
      // Internal node: recurse into children
      for (final child in node.children) {
        final result = _sortNodes(child, bboxes);
        node.numLines += result.numLines;
        node.numVerticalLines += result.numVertical;
      }
      // For vertical content split along x-axis: reverse to get right-to-left
      if (node.isXSplit && node.isVertical) {
        node.children = node.children.reversed.toList();
      }
    }
    return (numLines: node.numLines, numVertical: node.numVerticalLines);
  }

  // ---------------------------------------------------------------------------
  // Ranking (depth-first traversal)
  // ---------------------------------------------------------------------------

  int _getRanking(_BlockNode node, List<int> ranks, int rank) {
    var r = rank;
    for (final i in node.lineIdx) {
      ranks[i] = r;
      r += 1;
    }
    for (final child in node.children) {
      r = _getRanking(child, ranks, r);
    }
    return r;
  }
}

// =============================================================================
// Block Node (private helper class)
// =============================================================================

class _BlockNode {
  final int x0, y0, x1, y1;
  List<_BlockNode> children = [];
  List<int> lineIdx = [];
  int numLines = 0;
  int numVerticalLines = 0;

  _BlockNode({
    required this.x0,
    required this.y0,
    required this.x1,
    required this.y1,
  });

  /// True if all children share the same y-range (split was along x-axis).
  bool get isXSplit {
    for (final child in children) {
      if (y0 != child.y0 || y1 != child.y1) return false;
    }
    return true;
  }

  /// True if majority of lines are vertical (w < h).
  bool get isVertical => numLines < numVerticalLines * 2;
}
