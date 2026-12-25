part of 'kinetic_drag_selection.dart';

class _GeometryObserver extends CustomPainter {
  _GeometryObserver(this.onPaint);
  final VoidCallback onPaint;
  @override
  void paint(Canvas canvas, Size size) => onPaint();
  @override
  bool shouldRepaint(covariant _GeometryObserver oldDelegate) => false;
}

Rect? _measureSelectionRect(GlobalKey? key, GlobalKey viewport) {
  final box = key?.currentContext?.findRenderObject();
  final parent = viewport.currentContext?.findRenderObject();
  if (box is! RenderBox ||
      parent is! RenderBox ||
      !box.attached ||
      !parent.attached ||
      !box.hasSize ||
      !parent.hasSize ||
      box.size.isEmpty ||
      parent.size.isEmpty) {
    return null;
  }
  final transform = box.getTransformTo(null);
  if (!transform.determinant().isFinite || transform.determinant() == 0) {
    return null;
  }
  final global = MatrixUtils.transformRect(transform, Offset.zero & box.size);
  if (!global.left.isFinite ||
      !global.top.isFinite ||
      !global.right.isFinite ||
      !global.bottom.isFinite ||
      global.isEmpty) {
    return null;
  }
  var visible = global;
  RenderObject child = box;
  while (child.parent is RenderObject) {
    final ancestor = child.parent!;
    final clip = ancestor.describeApproximatePaintClip(child);
    if (clip != null) {
      final globalClip = MatrixUtils.transformRect(
        ancestor.getTransformTo(null),
        clip,
      );
      if (!globalClip.left.isFinite ||
          !globalClip.top.isFinite ||
          !globalClip.right.isFinite ||
          !globalClip.bottom.isFinite) {
        return null;
      }
      visible = visible.intersect(globalClip);
      if (visible.isEmpty) return null;
    }
    child = ancestor;
  }
  final rect = MatrixUtils.transformRect(
    box.getTransformTo(parent),
    Offset.zero & box.size,
  );
  if (!rect.left.isFinite ||
      !rect.top.isFinite ||
      !rect.right.isFinite ||
      !rect.bottom.isFinite ||
      rect.isEmpty ||
      !rect.overlaps(Offset.zero & parent.size)) {
    return null;
  }
  return rect;
}

List<(T, double)> _orderSelectionCenters<T>(
  List<(T, double)> centers,
  List<SelectionItem<T>> items,
) {
  final logical = {for (var i = 0; i < items.length; i++) items[i].id: i};
  final sorted = [...centers]
    ..sort((a, b) {
      final byPosition = a.$2.compareTo(b.$2);
      return byPosition != 0
          ? byPosition
          : logical[a.$1]!.compareTo(logical[b.$1]!);
    });
  final result = <(T, double)>[];
  for (final point in sorted) {
    if (result.isEmpty || result.last.$2 != point.$2) result.add(point);
  }
  return result;
}
