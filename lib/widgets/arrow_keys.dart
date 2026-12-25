import 'package:flutter/widgets.dart';
import 'package:flutter/services.dart';

/// Lets a swipe game be played with the keyboard: the arrow keys, and WASD
/// matched by key position (so it sits under the left hand on AZERTY too).
///
/// [onMove] gets a direction (-1, 0, 1 on each axis). A held key moves once:
/// repeats are swallowed. A click or drag on [child] takes the keys back, for
/// example after a toolbar button took focus. A board that mounts where focus
/// is shut off (a feed card waiting under the live one, inside ExcludeFocus)
/// takes the keys when that lifts, unless something else holds focus.
class ArrowKeys extends StatefulWidget {
  const ArrowKeys({
    super.key,
    required this.onMove,
    required this.child,
    this.horizontalOnly = false,
  });

  final void Function(int dx, int dy) onMove;
  final Widget child;

  /// Only left and right (A and D) move; up and down are left alone.
  final bool horizontalOnly;

  @override
  State<ArrowKeys> createState() => _ArrowKeysState();
}

class _ArrowKeysState extends State<ArrowKeys> {
  final FocusNode _focus = FocusNode(debugLabel: 'arrow keys');
  final List<FocusNode> _watched = [];
  bool _couldFocus = false;

  static final Map<PhysicalKeyboardKey, (int, int)> _moves = {
    PhysicalKeyboardKey.arrowLeft: (-1, 0),
    PhysicalKeyboardKey.keyA: (-1, 0),
    PhysicalKeyboardKey.arrowRight: (1, 0),
    PhysicalKeyboardKey.keyD: (1, 0),
    PhysicalKeyboardKey.arrowUp: (0, -1),
    PhysicalKeyboardKey.keyW: (0, -1),
    PhysicalKeyboardKey.arrowDown: (0, 1),
    PhysicalKeyboardKey.keyS: (0, 1),
  };

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _couldFocus = _focus.canRequestFocus;
      // ExcludeFocus flips a flag on an ancestor node, which then notifies its
      // listeners; autofocus only ever ran once, at mount.
      for (final FocusNode node in _focus.ancestors) {
        node.addListener(_onAncestorChanged);
        _watched.add(node);
      }
    });
  }

  void _onAncestorChanged() {
    final bool canFocus = _focus.canRequestFocus;
    final bool becameFocusable = canFocus && !_couldFocus;
    _couldFocus = canFocus;
    if (!becameFocusable || _focus.hasFocus) return;
    // Only from nowhere or from this board's own scope: a page pushed over the
    // game (whose scope regains focus after a cancelled back swipe) keeps it.
    final FocusNode? held = FocusManager.instance.primaryFocus;
    if (held == null ||
        (held is FocusScopeNode && _focus.ancestors.contains(held))) {
      _focus.requestFocus();
    }
  }

  @override
  void dispose() {
    for (final FocusNode node in _watched) {
      node.removeListener(_onAncestorChanged);
    }
    _focus.dispose();
    super.dispose();
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    final move = _moves[event.physicalKey];
    if (move == null || (widget.horizontalOnly && move.$1 == 0)) {
      return KeyEventResult.ignored;
    }
    if (event is KeyDownEvent) widget.onMove(move.$1, move.$2);
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      // Translucent, so a click in a gap between tiles counts too.
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => _focus.requestFocus(),
      child: Focus(
        focusNode: _focus,
        autofocus: true,
        onKeyEvent: _onKey,
        child: widget.child,
      ),
    );
  }
}
