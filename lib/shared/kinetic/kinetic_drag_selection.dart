import 'dart:async';
import 'dart:ui' show lerpDouble;
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show mapEquals, setEquals;
import 'package:flutter/gestures.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/semantics.dart' show OrdinalSortKey;

part 'kinetic_drag_selection_geometry.dart';

/// One stable logical choice. IDs must be unique for the lifetime of a snapshot.
class SelectionItem<T> {
  const SelectionItem({
    required this.id,
    required this.label,
    this.enabled = true,
  });
  final T id;
  final String label;
  final bool enabled;
}

/// Feature-owned committed matches and its optional lens anchor.
///
/// Supply fresh immutable collections when committed state or item order changes.
class SelectionSnapshot<T> {
  const SelectionSnapshot({
    required this.items,
    required this.visualMatchIds,
    required this.lensAnchorId,
  });
  final List<SelectionItem<T>> items;
  final Set<T> visualMatchIds;
  final T? lensAnchorId;
}

/// Read-only visual state; attach [layoutKey] to the box to be measured.
///
/// Place that key inside any transform applied to the selectable item. The
/// builder draws only: the selector owns interaction and semantics.
class SelectionItemView<T> {
  const SelectionItemView({
    required this.id,
    required this.layoutKey,
    required this.isCommittedMatch,
    required this.isPreviewCandidate,
    required this.isLensAnchor,
  });
  final T id;
  final GlobalKey layoutKey;
  final bool isCommittedMatch;
  final bool isPreviewCandidate;
  final bool isLensAnchor;
}

class _SafeHorizontalDrag extends HorizontalDragGestureRecognizer {
  _SafeHorizontalDrag({super.debugOwner});
  bool Function(PointerDownEvent)? allow;
  @override
  void addAllowedPointer(PointerDownEvent event) {
    if (allow?.call(event) ?? true) super.addAllowedPointer(event);
  }
}

class _SafeVerticalDrag extends VerticalDragGestureRecognizer {
  _SafeVerticalDrag({super.debugOwner});
  bool Function(PointerDownEvent)? allow;
  @override
  void addAllowedPointer(PointerDownEvent event) {
    if (allow?.call(event) ?? true) super.addAllowedPointer(event);
  }
}

class _SafeLongPress extends LongPressGestureRecognizer {
  _SafeLongPress({super.debugOwner});
  bool Function(PointerDownEvent)? allow;
  @override
  void addAllowedPointer(PointerDownEvent event) {
    if (allow?.call(event) ?? true) super.addAllowedPointer(event);
  }
}

/// Shared selection interaction with feature-owned committed state.
///
/// [feedback] requests one logical preview tick per observed crossing. Set
/// [commitFeedback] only when the caller's existing commit path needs it.
/// If [notifySameValue] is false, [isSameValue] must identify equal values;
/// visual matches alone cannot establish equality for derived presets.
/// Scrollable instances need bounded constraints along their scroll axis.
class KineticDragSelection<T> extends StatefulWidget {
  const KineticDragSelection({
    super.key,
    required this.snapshot,
    required this.onCommit,
    required this.feedback,
    required this.notifySameValue,
    required this.itemBuilder,
    this.axis = Axis.horizontal,
    this.scrollable = false,
    this.commitFeedback = false,
    this.isSameValue,
    this.expandItems = false,
    this.itemSpacing = 0,
    this.lensRadius = 14,
    this.lensDecoration,
    this.showLensOnlyWhileDragging = false,
  });
  final SelectionSnapshot<T> snapshot;
  final ValueChanged<T> onCommit;
  final VoidCallback feedback;
  final bool notifySameValue;
  final Axis axis;
  final bool scrollable;
  final bool commitFeedback;
  final bool Function(T id)? isSameValue;
  final bool expandItems;
  final double itemSpacing;
  final double lensRadius;
  final BoxDecoration? lensDecoration;
  final bool showLensOnlyWhileDragging;
  final Widget Function(BuildContext, SelectionItemView<T>) itemBuilder;
  @override
  State<KineticDragSelection<T>> createState() =>
      _KineticDragSelectionState<T>();
}

class _KineticDragSelectionState<T> extends State<KineticDragSelection<T>>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  final _keys = <T, GlobalKey>{};
  final _viewport = GlobalKey();
  final _scroll = ScrollController();
  Timer? _edgeTimer;
  Offset? _lastPosition;
  T? _lastTick;
  final Set<int> _pointers = {};
  bool _blocked = false;
  Rect? _lens;
  bool _held = false;
  T? _pressedId;
  DateTime? _pressedAt;
  Timer? _pressReleaseTimer;
  late final AnimationController _spring;
  T? _springTarget;
  Map<T, Rect>? _previousRects;
  bool _geometryQueued = false;
  T? _highlightedFocusId;
  Rect? _focusRect;

  Rect? _rect(T id) => _measureSelectionRect(_keys[id], _viewport);

  void _observeGeometry() {
    if (_geometryQueued) return;
    _geometryQueued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _geometryQueued = false;
      if (!mounted) return;
      final focused = _highlightedFocusId;
      final focusRect = focused == null ? null : _rect(focused);
      if (focusRect != _focusRect) setState(() => _focusRect = focusRect);
      if (_dragging) return;
      if (_spring.isAnimating) {
        final target = _springTarget;
        if (target != null && _rect(target) != null) return;
        _spring.stop();
      }
      final id = widget.snapshot.lensAnchorId;
      final rect = id == null ? null : _rect(id);
      if (rect != _lens) setState(() => _lens = rect);
    });
  }

  T? _candidate;
  bool _dragging = false;
  Offset? _down;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _spring = AnimationController.unbounded(vsync: this)
      ..addListener(() {
        if (!mounted || _lens == null) return;
        final current = _lens!;
        setState(
          () => _lens = widget.axis == Axis.horizontal
              ? Rect.fromLTWH(
                  _spring.value,
                  current.top,
                  current.width,
                  current.height,
                )
              : Rect.fromLTWH(
                  current.left,
                  _spring.value,
                  current.width,
                  current.height,
                ),
        );
      });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context) && _spring.isAnimating) {
      _spring.stop();
      final target = _springTarget;
      _lens = target == null ? null : _rect(target);
    }
  }

  @override
  void didUpdateWidget(covariant KineticDragSelection<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    final old = oldWidget.snapshot;
    final next = widget.snapshot;
    if (!next.items.any(
      (item) => item.enabled && item.id == _highlightedFocusId,
    )) {
      _highlightedFocusId = null;
      _focusRect = null;
    }
    final itemsChanged =
        old.items.length != next.items.length ||
        List.generate(old.items.length, (i) => i).any(
          (i) =>
              i >= next.items.length ||
              old.items[i].id != next.items[i].id ||
              old.items[i].enabled != next.items[i].enabled ||
              old.items[i].label != next.items[i].label,
        );
    if (itemsChanged ||
        oldWidget.axis != widget.axis ||
        oldWidget.scrollable != widget.scrollable ||
        old.lensAnchorId != next.lensAnchorId ||
        !setEquals(old.visualMatchIds, next.visualMatchIds)) {
      _edgeTimer?.cancel();
      final acceptedSettlement =
          !itemsChanged &&
          oldWidget.axis == widget.axis &&
          oldWidget.scrollable == widget.scrollable &&
          !_dragging &&
          _spring.isAnimating &&
          next.lensAnchorId == _springTarget;
      if (!acceptedSettlement) {
        _spring.stop();
        _lens = null;
      }
      _down = null;
      _candidate = null;
      _dragging = false;
      _held = false;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && mounted) {
      _edgeTimer?.cancel();
      _spring.stop();
      _pointers.clear();
      _blocked = false;
      setState(() {
        _down = null;
        _candidate = null;
        _dragging = false;
        _held = false;
        _lastTick = null;
        _lens = null;
        _highlightedFocusId = null;
        _focusRect = null;
      });
    }
  }

  @override
  void deactivate() {
    _edgeTimer?.cancel();
    _spring.stop();
    _down = null;
    _candidate = null;
    _dragging = false;
    _held = false;
    _pointers.clear();
    _blocked = false;
    _lens = null;
    _highlightedFocusId = null;
    _focusRect = null;
    super.deactivate();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _edgeTimer?.cancel();
    _pressReleaseTimer?.cancel();
    _scroll.dispose();
    _spring.dispose();
    super.dispose();
  }

  double _axis(Offset point) =>
      widget.axis == Axis.horizontal ? point.dx : point.dy;

  List<(T, double)> _orderedCenters(List<(T, double)> centers) =>
      _orderSelectionCenters(centers, widget.snapshot.items);

  void _observe(Offset global, {required bool crossing}) {
    _lastPosition = global;
    final viewport = _viewport.currentContext?.findRenderObject();
    if (_dragging && _spring.isAnimating) _spring.stop();
    if (viewport is! RenderBox || !viewport.attached || !viewport.hasSize) {
      return;
    }
    final rawLocal = viewport.globalToLocal(global);
    if (!rawLocal.dx.isFinite || !rawLocal.dy.isFinite) return;
    final local = Offset(
      rawLocal.dx.clamp(0.0, viewport.size.width),
      rawLocal.dy.clamp(0.0, viewport.size.height),
    );
    final position = _axis(local);
    final rects = <T, Rect>{};
    for (final item in widget.snapshot.items) {
      final rect = item.enabled ? _rect(item.id) : null;
      if (rect != null) rects[item.id] = rect;
    }
    if (rects.isEmpty) {
      setState(() {
        _candidate = null;
        _lens = null;
      });
      return;
    }
    final centers = [
      for (final item in widget.snapshot.items)
        if (rects[item.id] != null) (item.id, _axis(rects[item.id]!.center)),
    ];
    var nearest = centers.first;
    for (final value in centers.skip(1)) {
      if ((value.$2 - position).abs() < (nearest.$2 - position).abs()) {
        nearest = value;
      }
    }
    if (crossing && _candidate != null && nearest.$1 != _candidate) {
      final sameGeometry = mapEquals(_previousRects, rects);
      final sorted = _orderedCenters(centers);
      final start = sorted.indexWhere((e) => e.$1 == _candidate);
      final end = sorted.indexWhere((e) => e.$1 == nearest.$1);
      if (sameGeometry && start >= 0 && end >= 0) {
        final direction = end > start ? 1 : -1;
        for (
          var i = start + direction;
          direction > 0 ? i <= end : i >= end;
          i += direction
        ) {
          widget.feedback();
          _lastTick = sorted[i].$1;
        }
      } else {
        widget.feedback();
        _lastTick = nearest.$1;
      }
    }
    _previousRects = rects;
    var rect = rects[nearest.$1]!;
    final ordered = _orderedCenters(centers);
    for (var i = 0; i + 1 < ordered.length; i++) {
      final left = ordered[i], right = ordered[i + 1];
      if (position >= left.$2 && position <= right.$2 && right.$2 > left.$2) {
        final fraction = (position - left.$2) / (right.$2 - left.$2);
        final a = rects[left.$1]!, b = rects[right.$1]!;
        rect = Rect.fromLTWH(
          lerpDouble(a.left, b.left, fraction)!,
          lerpDouble(a.top, b.top, fraction)!,
          lerpDouble(a.width, b.width, fraction)!,
          lerpDouble(a.height, b.height, fraction)!,
        );
        break;
      }
    }
    Rect? nextLens;
    if (_dragging) {
      if (widget.axis == Axis.horizontal) {
        final left = (local.dx - rect.width / 2).clamp(
          0.0,
          (viewport.size.width - rect.width).clamp(0.0, double.infinity),
        );
        nextLens = Rect.fromLTWH(left, rect.top, rect.width, rect.height);
      } else {
        final top = (local.dy - rect.height / 2).clamp(
          0.0,
          (viewport.size.height - rect.height).clamp(0.0, double.infinity),
        );
        nextLens = Rect.fromLTWH(rect.left, top, rect.width, rect.height);
      }
    }
    setState(() {
      _candidate = nearest.$1;
      if (_dragging) _lens = nextLens;
    });
    _updateEdge(rawLocal, viewport.size);
  }

  void _updateEdge(Offset position, Size size) {
    _edgeTimer?.cancel();
    if (!widget.scrollable || !_dragging || !_scroll.hasClients) return;
    if (position.dx < 0 ||
        position.dy < 0 ||
        position.dx > size.width ||
        position.dy > size.height) {
      return;
    }
    final extent = widget.axis == Axis.horizontal ? size.width : size.height;
    final point = _axis(position);
    // Edge-scroll policy from the reviewed interaction study: 12% viewport.
    final zone = extent * .12;
    final physicalDirection = point < zone
        ? -1
        : point > extent - zone
        ? 1
        : 0;
    final axisDirection = _scroll.position.axisDirection;
    final direction =
        axisDirection == AxisDirection.left || axisDirection == AxisDirection.up
        ? -physicalDirection
        : physicalDirection;
    if (direction == 0) return;
    _edgeTimer = Timer.periodic(const Duration(milliseconds: 80), (_) {
      if (!mounted ||
          !_dragging ||
          !_scroll.hasClients ||
          _lastPosition == null) {
        _edgeTimer?.cancel();
        return;
      }
      final position = _scroll.position;
      final next = (position.pixels + direction * 8).clamp(
        position.minScrollExtent,
        position.maxScrollExtent,
      );
      if (next == position.pixels) {
        _edgeTimer?.cancel();
        return;
      }
      _scroll.jumpTo(next);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _dragging && _lastPosition != null) {
          _observe(_lastPosition!, crossing: true);
        }
      });
    });
  }

  void _start(DragStartDetails details) {
    if (_blocked ||
        _down == null ||
        (_axis(details.globalPosition) - _axis(_down!)).abs() < kTouchSlop) {
      return;
    }
    _dragging = true;
    _observe(details.globalPosition, crossing: true);
  }

  void _update(DragUpdateDetails details) {
    if (_blocked) return;
    if (!_dragging &&
        _down != null &&
        (_axis(details.globalPosition) - _axis(_down!)).abs() >= kTouchSlop) {
      _dragging = true;
    }
    if (_dragging) _observe(details.globalPosition, crossing: true);
  }

  void _cancel() {
    _edgeTimer?.cancel();
    _spring.stop();
    setState(() {
      _candidate = null;
      _dragging = false;
      _held = false;
      _down = null;
      _previousRects = null;
      _lastTick = null;
      _lens = null;
    });
  }

  void _settle(T id) {
    final target = _rect(id);
    if (target == null) {
      setState(() => _lens = null);
      return;
    }
    final from = _lens ?? target;
    final start = widget.axis == Axis.horizontal ? from.left : from.top;
    final end = widget.axis == Axis.horizontal ? target.left : target.top;
    _spring.stop();
    _springTarget = id;
    setState(
      () => _lens = widget.axis == Axis.horizontal
          ? Rect.fromLTWH(start, target.top, target.width, target.height)
          : Rect.fromLTWH(target.left, start, target.width, target.height),
    );
    if (MediaQuery.disableAnimationsOf(context) || start == end) {
      setState(() => _lens = target);
    } else {
      _spring.animateWith(
        SpringSimulation(
          const SpringDescription(mass: 1, stiffness: 320, damping: 30),
          start,
          end,
          0,
        ),
      );
    }
  }

  void _commit(T id) {
    _edgeTimer?.cancel();
    if (!_valid || _rect(id) == null) {
      _cancel();
      return;
    }
    _settle(id);
    final shouldNotify =
        widget.notifySameValue || !(widget.isSameValue?.call(id) ?? true);
    if (shouldNotify && widget.commitFeedback && _lastTick != id) {
      widget.feedback();
    }
    if (shouldNotify) {
      widget.onCommit(id);
    }
    if (!mounted) return;
    setState(() {
      _candidate = null;
      _dragging = false;
      _held = false;
      _down = null;
      _lastTick = null;
    });
  }

  void _end() {
    if (_dragging && _lastPosition != null) {
      _observe(_lastPosition!, crossing: true);
    }
    final id = _candidate;
    if (id == null || !_dragging || _rect(id) == null) {
      _cancel();
      return;
    }
    _commit(id);
  }

  void _holdStart(LongPressStartDetails details) {
    if (_down == null || _blocked) return;
    _dragging = true;
    _held = true;
    _observe(details.globalPosition, crossing: false);
  }

  bool get _valid {
    final ids = widget.snapshot.items.map((item) => item.id).toSet();
    final anchor = widget.snapshot.lensAnchorId;
    return (widget.notifySameValue || widget.isSameValue != null) &&
        ids.length == widget.snapshot.items.length &&
        widget.snapshot.items.every((item) => item.id != null) &&
        widget.snapshot.visualMatchIds.every(ids.contains) &&
        (anchor == null || widget.snapshot.visualMatchIds.contains(anchor));
  }

  bool _allowPointer(PointerDownEvent event) {
    if (Theme.of(context).platform != TargetPlatform.iOS ||
        !Navigator.canPop(context)) {
      return true;
    }
    final media = MediaQuery.of(context);
    final leading = Directionality.of(context) == TextDirection.ltr
        ? media.padding.left
        : media.padding.right;
    // Cupertino's interactive back region uses max(20, leading safe inset).
    final width = leading > 20 ? leading : 20.0;
    return Directionality.of(context) == TextDirection.ltr
        ? event.position.dx >= width
        : event.position.dx <= media.size.width - width;
  }

  Map<Type, GestureRecognizerFactory> _recognizers({
    required bool drag,
    required bool hold,
  }) => {
    if (drag && widget.axis == Axis.horizontal)
      _SafeHorizontalDrag:
          GestureRecognizerFactoryWithHandlers<_SafeHorizontalDrag>(
            () => _SafeHorizontalDrag(debugOwner: this),
            (recognizer) {
              recognizer.allow = _allowPointer;
              recognizer.onStart = _start;
              recognizer.onUpdate = _update;
              recognizer.onEnd = (_) => _end();
              recognizer.onCancel = () {
                if (_dragging && !_held) _cancel();
              };
            },
          ),
    if (drag && widget.axis == Axis.vertical)
      _SafeVerticalDrag:
          GestureRecognizerFactoryWithHandlers<_SafeVerticalDrag>(
            () => _SafeVerticalDrag(debugOwner: this),
            (recognizer) {
              recognizer.allow = _allowPointer;
              recognizer.onStart = _start;
              recognizer.onUpdate = _update;
              recognizer.onEnd = (_) => _end();
              recognizer.onCancel = () {
                if (_dragging && !_held) _cancel();
              };
            },
          ),
    if (hold)
      _SafeLongPress: GestureRecognizerFactoryWithHandlers<_SafeLongPress>(
        () => _SafeLongPress(debugOwner: this),
        (recognizer) {
          recognizer.allow = _allowPointer;
          recognizer.onLongPressStart = _holdStart;
          recognizer.onLongPressMoveUpdate = (details) {
            if (_held && !_blocked) {
              _observe(details.globalPosition, crossing: true);
            }
          };
          recognizer.onLongPressEnd = (_) {
            if (_held && !_blocked) _end();
          };
          recognizer.onLongPressCancel = () {
            if (_held) _cancel();
          };
        },
      ),
  };

  void _clearPressed({bool immediate = false}) {
    _pressReleaseTimer?.cancel();
    _pressReleaseTimer = null;
    if (_pressedId == null) return;
    final reduceMotion = mounted && MediaQuery.disableAnimationsOf(context);
    final pressedAt = _pressedAt;
    if (immediate || reduceMotion || pressedAt == null) {
      _pressedAt = null;
      if (mounted) {
        setState(() => _pressedId = null);
      } else {
        _pressedId = null;
      }
      return;
    }
    final remaining =
        const Duration(milliseconds: 55) - DateTime.now().difference(pressedAt);
    if (remaining <= Duration.zero) {
      _pressedAt = null;
      if (mounted) {
        setState(() => _pressedId = null);
      } else {
        _pressedId = null;
      }
      return;
    }
    _pressReleaseTimer = Timer(remaining, () {
      _pressedAt = null;
      if (mounted) {
        setState(() => _pressedId = null);
      }
    });
  }

  Widget _buildItemNode(BuildContext context, SelectionItem<T> item) {
    final index = widget.snapshot.items.indexOf(item);
    final isPressed = _pressedId == item.id && !_dragging && !_held;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final node = Semantics(
      container: true,
      button: true,
      enabled: item.enabled,
      selected: widget.snapshot.visualMatchIds.contains(item.id),
      label: item.label,
      value: '${index + 1} / ${widget.snapshot.items.length}',
      sortKey: OrdinalSortKey(index.toDouble()),
      onTap: item.enabled ? () => _commit(item.id) : null,
      child: FocusableActionDetector(
        enabled: item.enabled,
        includeFocusSemantics: false,
        onShowFocusHighlight: (show) {
          if (show) {
            if (_highlightedFocusId != item.id) {
              setState(() {
                _highlightedFocusId = item.id;
                _focusRect = _rect(item.id);
              });
            }
          } else if (_highlightedFocusId == item.id) {
            setState(() {
              _highlightedFocusId = null;
              _focusRect = null;
            });
          }
        },
        actions: <Type, Action<Intent>>{
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              _commit(item.id);
              return null;
            },
          ),
        },
        child: RawGestureDetector(
          gestures: _recognizers(
            drag:
                widget.scrollable &&
                item.enabled &&
                item.id == widget.snapshot.lensAnchorId,
            hold: false,
          ),
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            onTap: item.enabled
                ? () {
                    if (_down != null && !_blocked) _commit(item.id);
                  }
                : null,
            child: ExcludeSemantics(
              child: IgnorePointer(
                child: AnimatedScale(
                  scale: isPressed && !reduceMotion ? 0.945 : 1.0,
                  duration: reduceMotion
                      ? Duration.zero
                      : Duration(milliseconds: isPressed ? 65 : 220),
                  curve: isPressed ? Curves.easeOutCubic : Curves.easeOutBack,
                  child: widget.itemBuilder(
                    context,
                    SelectionItemView(
                      id: item.id,
                      layoutKey: _keys.putIfAbsent(item.id, () => GlobalKey()),
                      isCommittedMatch: widget.snapshot.visualMatchIds.contains(
                        item.id,
                      ),
                      isPreviewCandidate: _candidate == item.id && _dragging,
                      isLensAnchor: item.id == widget.snapshot.lensAnchorId,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    if (widget.expandItems && !widget.scrollable) {
      return Expanded(child: node);
    }
    return node;
  }

  Widget _items(BuildContext context) {
    final items = widget.snapshot.items;
    final spacer = widget.itemSpacing > 0
        ? (widget.axis == Axis.horizontal
              ? SizedBox(width: widget.itemSpacing)
              : SizedBox(height: widget.itemSpacing))
        : null;
    return Flex(
      direction: widget.axis,
      mainAxisSize: widget.expandItems && !widget.scrollable
          ? MainAxisSize.max
          : MainAxisSize.min,
      crossAxisAlignment: widget.axis == Axis.vertical
          ? CrossAxisAlignment.stretch
          : CrossAxisAlignment.center,
      children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0 && spacer != null) spacer,
          _buildItemNode(context, items[i]),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_valid) {
      assert(() {
        debugPrint('KineticDragSelection: inconsistent selection snapshot');
        return true;
      }());
      return const SizedBox.shrink();
    }
    return Listener(
      onPointerDown: (event) {
        _pointers.add(event.pointer);
        if (_pointers.length > 1) {
          _blocked = true;
          _cancel();
          return;
        }
        _blocked = false;
        // Taps still enter the arena at the edge; drag recognizers there
        // yield to the route's interactive back gesture.
        final viewport = _viewport.currentContext?.findRenderObject();
        if (viewport is! RenderBox || !viewport.attached) return;
        final local = viewport.globalToLocal(event.position);
        T? hitId;
        for (final item in widget.snapshot.items) {
          if (item.enabled && (_rect(item.id)?.contains(local) ?? false)) {
            hitId = item.id;
            break;
          }
        }
        if (hitId == null) {
          _down = null;
          return;
        }
        _down = event.position;
        _lastTick = null;
        _pressReleaseTimer?.cancel();
        _pressReleaseTimer = null;
        _pressedAt = DateTime.now();
        if (_pressedId != hitId) {
          setState(() => _pressedId = hitId);
        }
        _observe(event.position, crossing: false);
      },
      onPointerUp: (event) {
        _pointers.remove(event.pointer);
        _clearPressed();
        if (_pointers.isEmpty && _blocked) {
          _blocked = false;
          _down = null;
        }
      },
      onPointerCancel: (event) {
        _pointers.remove(event.pointer);
        _clearPressed(immediate: true);
        _cancel();
        if (_pointers.isEmpty) _blocked = false;
      },
      child: RawGestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        gestures: _recognizers(drag: !widget.scrollable, hold: true),
        child: CustomPaint(
          foregroundPainter: _GeometryObserver(_observeGeometry),
          child: Stack(
            key: _viewport,
            clipBehavior: Clip.hardEdge,
            children: [
              if (_lens != null &&
                  (!widget.showLensOnlyWhileDragging || _held || _dragging))
                Positioned.fromRect(
                  rect: _lens!,
                  child: IgnorePointer(
                    child: AnimatedScale(
                      key: const ValueKey('kinetic-selection-scale'),
                      scale: _held && !MediaQuery.disableAnimationsOf(context)
                          ? 1.05
                          : 1,
                      duration: MediaQuery.disableAnimationsOf(context)
                          ? Duration.zero
                          : const Duration(milliseconds: 120),
                      child: DecoratedBox(
                        key: const ValueKey('kinetic-selection-lens'),
                        decoration:
                            widget.lensDecoration ??
                            BoxDecoration(
                              color: Theme.of(
                                context,
                              ).colorScheme.primary.withValues(alpha: .18),
                              borderRadius: BorderRadius.circular(
                                widget.lensRadius,
                              ),
                            ),
                      ),
                    ),
                  ),
                ),
              widget.scrollable
                  ? SingleChildScrollView(
                      controller: _scroll,
                      scrollDirection: widget.axis,
                      child: _items(context),
                    )
                  : _items(context),
              if (_focusRect != null && _highlightedFocusId != null)
                Positioned.fromRect(
                  rect: _focusRect!,
                  child: IgnorePointer(
                    child: ExcludeSemantics(
                      child: DecoratedBox(
                        key: const ValueKey('kinetic-selection-focus'),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(
                            widget.lensRadius,
                          ),
                          border: Border.all(
                            color: Theme.of(context).colorScheme.primary,
                            width: 2,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
