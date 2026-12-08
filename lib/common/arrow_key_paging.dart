import 'package:flutter/widgets.dart';

/// Called with ← or → ([TraversalDirection.left] or
/// [TraversalDirection.right]); returns whether it used the key.
typedef ArrowKeyPager = bool Function(TraversalDirection direction);

/// Lets a pager (Home's passage cards) take the plain ← and → keys.
///
/// Flutter binds those keys to [DirectionalFocusIntent], whose handler runs
/// before any [HardwareKeyboard] handler an app adds. It moves focus into
/// whatever lies to the left or right, often a button on a neighboring
/// card, and scrolls back to it. [ArrowKeyPagingAction] replaces that
/// handler for the whole app: it offers the key to the registered pagers
/// first, newest first, and moves focus as usual when none of them takes
/// it. Each pager decides for itself when it wants the key, e.g. only when
/// no particular widget has focus.
class ArrowKeyPaging {
  ArrowKeyPaging._();

  static final List<ArrowKeyPager> _pagers = [];

  static void register(ArrowKeyPager pager) => _pagers.add(pager);

  static void unregister(ArrowKeyPager pager) => _pagers.remove(pager);

  static bool _offer(TraversalDirection direction) {
    if (direction != TraversalDirection.left &&
        direction != TraversalDirection.right) {
      return false;
    }
    for (final ArrowKeyPager pager in _pagers.reversed.toList()) {
      if (pager(direction)) return true;
    }
    return false;
  }

  /// Wraps the app (below [WidgetsApp], e.g. in [MaterialApp.builder]) so
  /// the arrow keys reach the pagers.
  static Widget wrap(Widget child) => Actions(
        actions: <Type, Action<Intent>>{
          DirectionalFocusIntent: ArrowKeyPagingAction(),
        },
        child: child,
      );
}

/// [DirectionalFocusAction] that first offers ← and → to [ArrowKeyPaging].
class ArrowKeyPagingAction extends DirectionalFocusAction {
  @override
  void invoke(DirectionalFocusIntent intent) {
    if (ArrowKeyPaging._offer(intent.direction)) return;
    super.invoke(intent);
  }
}
