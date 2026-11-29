/// The round overlay layer — a [RoundLottieDialog] or [PlayerAnsweredDialog]
/// rendered *inside* the game page's own subtree instead of on a `DialogRoute`
/// of its own.
///
/// Why it exists: every dialog in this app is a route on the one root
/// Navigator, and a route's z-order is its position in the Navigator's
/// history. A round overlay pushed while another dialog is open therefore
/// landed on top of it, and there is no supported way to insert a route
/// *below* one already in the history (`replaceRouteBelow` would replace the
/// page itself, and an `Overlay.insert(below:)` entry is re-appended to the
/// top by `Overlay.rearrange` on the next route push or pop).
///
/// Rendering the overlay as a widget in the page subtree sidesteps the
/// ordering problem entirely: every `DialogRoute` is, structurally, above the
/// page route that hosts this layer. No ordering has to be maintained, so
/// nothing can invert it.
///
/// Only the two round informational overlays use this. Everything else —
/// the result, settings, interaction and confirmation dialogs — keeps the
/// normal dialog route, and their barriers stay authoritative over this layer.
library;

import 'dart:async';

import 'package:clock/clock.dart';
import 'package:coreapp/coreapp.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../dialogs/player_answered_dialog.dart';
import '../dialogs/round_lottie_dialog.dart';

/// One showing overlay, identified by [token].
///
/// The token, not the widget, is what a dismissal names: two round overlays
/// can be equal widgets, and a timer that fires late must never close the
/// overlay that replaced its own.
@immutable
class RoundSubPanel {
  const RoundSubPanel({required this.token, required this.child});

  final int token;
  final Widget child;
}

/// Holds the overlay currently on screen, and the future the round-dialog
/// queue is waiting on.
///
/// The queue's contract is the only thing that matters here: `show` returns a
/// future that completes when the overlay leaves the screen, exactly as
/// `showDialog`'s did. `_enqueueRoundDialog` / `_roundDialogChain` are
/// untouched and cannot tell the difference.
class RoundSubPanelController extends AutoDisposeNotifier<RoundSubPanel?> {
  /// The shortest time a banner stays up before another may replace it.
  ///
  /// Without it a turn change, a timer message and a result could replace
  /// each other within a second, each cut off before it could be read, which
  /// made a fast game look hurried rather than quick.
  static const minVisible = Duration(milliseconds: 1000);

  Completer<void>? _completer;
  int _nextToken = 0;

  /// When the showing banner came up.
  DateTime? _shownAt;

  /// Brings in the waiting banner once the showing one has had its time.
  Timer? _settling;

  /// The one banner waiting for the showing one to settle. A newer arrival
  /// replaces it: the game never falls behind its own messages.
  ({Widget child, Completer<void> completer})? _waiting;

  @override
  RoundSubPanel? build() {
    ref.onDispose(() {
      _settling?.cancel();
      _releaseWaiting();
      _finish();
    });
    return null;
  }

  /// Shows [child] and returns the future the caller awaits.
  ///
  /// With fast pacing, if a banner has been up for less than [minVisible],
  /// [child] waits until
  /// it has, then replaces it. Of several that arrive meanwhile only the
  /// newest is shown; the others' futures complete at once. Classic pacing
  /// queues its overlays itself and never asks for two at once.
  Future<void> show(Widget child) {
    final completer = Completer<void>();
    final shownAt = _shownAt;
    final age = shownAt == null ? null : clock.now().difference(shownAt);
    if (GamePace.fast && state != null && age != null && age < minVisible) {
      _releaseWaiting();
      _waiting = (child: child, completer: completer);
      _settling ??= Timer(minVisible - age, _showWaiting);
      return completer.future;
    }
    _present(child, completer);
    return completer.future;
  }

  void _present(Widget child, Completer<void> completer) {
    // The queue never asks for two at once, but an unqueued caller could:
    // release the previous waiter rather than leaving its future hanging
    // forever, which would stall the round's whole chain.
    _finish();
    _completer = completer;
    _shownAt = clock.now();
    state = RoundSubPanel(token: _nextToken++, child: child);
  }

  void _showWaiting() {
    _settling?.cancel();
    _settling = null;
    final waiting = _waiting;
    _waiting = null;
    if (waiting != null) {
      _present(waiting.child, waiting.completer);
    }
  }

  void _releaseWaiting() {
    final waiting = _waiting;
    _waiting = null;
    if (waiting != null && !waiting.completer.isCompleted) {
      waiting.completer.complete();
    }
  }

  /// Removes the overlay [token] names, if it is still the one showing. A
  /// banner waiting behind it is shown straight away.
  void dismiss(int token) {
    if (state?.token != token) {
      return;
    }
    _finish();
    state = null;
    _shownAt = null;
    _showWaiting();
  }

  void _finish() {
    final completer = _completer;
    _completer = null;
    if (completer != null && !completer.isCompleted) {
      completer.complete();
    }
  }
}

final roundSubPanelProvider =
    NotifierProvider.autoDispose<RoundSubPanelController, RoundSubPanel?>(
  RoundSubPanelController.new,
);

/// Hands the hosted overlay its own dismissal, so it never has to reach for
/// the Navigator to close itself.
class RoundSubPanelScope extends InheritedWidget {
  const RoundSubPanelScope({
    super.key,
    required this.dismiss,
    required super.child,
  });

  final VoidCallback dismiss;

  static VoidCallback? maybeOf(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<RoundSubPanelScope>()
      ?.dismiss;

  @override
  bool updateShouldNotify(RoundSubPanelScope oldWidget) =>
      dismiss != oldWidget.dismiss;
}

/// The layer itself. Render it as the last child of the game page's stack.
///
/// It reproduces what the dialog route gave the overlay and nothing more: the
/// same `Colors.black54` scrim, and a barrier that swallows taps so the round
/// underneath stays untouchable while an overlay is up — the
/// `barrierDismissible: false` behaviour every round overlay already had. A
/// regular dialog opened on top brings its own barrier, which is above this
/// one and therefore stays the authoritative one.
class RoundSubPanelLayer extends ConsumerStatefulWidget {
  const RoundSubPanelLayer({super.key});

  /// Classic: matches the Material dialog route's own entrance.
  static const classicFadeDuration = Duration(milliseconds: 150);

  /// Fast: how long a banner takes to come in, and to go.
  static const enterDuration = Duration(milliseconds: 380);
  static const exitDuration = Duration(milliseconds: 240);

  @override
  ConsumerState<RoundSubPanelLayer> createState() => _RoundSubPanelLayerState();
}

class _RoundSubPanelLayerState extends ConsumerState<RoundSubPanelLayer> {
  /// The page route hosting this layer, watched so the overlay leaves with
  /// it.
  ///
  /// A dialog route used to be removed by whatever popped the game screen —
  /// `popUntil` took it along. A sub-panel is not a route, so nothing pops it:
  /// this listener is what replaces that. The route's animation reverses the
  /// moment it is popped, which is the earliest signal available and lands in
  /// the same frame.
  ModalRoute<Object?>? _route;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (identical(route, _route)) {
      return;
    }
    _route?.animation?.removeStatusListener(_onRouteStatusChanged);
    _route = route;
    _route?.animation?.addStatusListener(_onRouteStatusChanged);
  }

  void _onRouteStatusChanged(AnimationStatus status) {
    if (!mounted || _route?.isActive != false) {
      return;
    }
    // Completing rather than merely hiding: the queue is waiting on this
    // overlay's future, and everything still behind it in the chain then
    // resolves through the presenter's own canPresent guard — which is
    // already false for a route on its way out. Same outcome the forced pop
    // of a dialog route produced.
    final panel = ref.read(roundSubPanelProvider);
    if (panel != null) {
      ref.read(roundSubPanelProvider.notifier).dismiss(panel.token);
    }
  }

  @override
  void dispose() {
    _route?.animation?.removeStatusListener(_onRouteStatusChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final panel = ref.watch(roundSubPanelProvider);
    // A route on its way out takes its overlay with it, in the same frame the
    // pop happens — before the exit transition, not after it.
    if (_route?.isActive == false) {
      return const SizedBox.shrink();
    }
    if (!GamePace.fast) {
      return _classicOverlay(panel);
    }
    // Banners slide and fade in, and fade out, rather than popping in and
    // out: the outgoing one is nearly gone before the next one arrives, so a
    // replacement reads as one message handing over to the next.
    return AnimatedSwitcher(
      duration: RoundSubPanelLayer.enterDuration,
      reverseDuration: RoundSubPanelLayer.exitDuration,
      switchInCurve: const Interval(0.35, 1, curve: Curves.easeOutCubic),
      switchOutCurve: Curves.easeInCubic,
      layoutBuilder: (current, previous) => Stack(
        fit: StackFit.expand,
        children: [...previous, if (current != null) current],
      ),
      transitionBuilder: (child, animation) => FadeTransition(
        opacity: animation,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, -0.04),
            end: Offset.zero,
          ).animate(animation),
          child: child,
        ),
      ),
      child: panel == null
          ? const SizedBox.shrink(key: ValueKey('no-round-panel'))
          : RoundSubPanelScope(
              // Keyed by token so a replacement overlay gets a fresh State —
              // its auto-dismiss timer starts from the beginning, the way a
              // new dialog route's would.
              key: ValueKey(panel.token),
              dismiss: () =>
                  ref.read(roundSubPanelProvider.notifier).dismiss(panel.token),
              // A slim banner across the top strip (over the settings row and
              // the round title, which never change mid-round) that never
              // takes a tap. The scoreboard, timer, question, answers and the
              // round's own controls stay visible and playable.
              child: IgnorePointer(
                child: Align(
                  alignment: const Alignment(0, -0.74),
                  child: FractionallySizedBox(
                    widthFactor: 0.94,
                    heightFactor: 0.12,
                    child: panel.child is RoundLottieDialog
                        ? (panel.child as RoundLottieDialog).asBanner()
                        : panel.child,
                  ),
                ),
              ),
            ),
    );
  }

  /// Classic pacing: the overlay the released apps show, unchanged — a modal
  /// card over a scrim that swallows taps, with a short fade in.
  Widget _classicOverlay(RoundSubPanel? panel) {
    if (panel == null) {
      return const SizedBox.shrink();
    }
    return RoundSubPanelScope(
      dismiss: () =>
          ref.read(roundSubPanelProvider.notifier).dismiss(panel.token),
      // Keyed by token so a replacement overlay gets a fresh State — its
      // auto-dismiss timer starts from the beginning, the way a new dialog
      // route's would.
      child: TweenAnimationBuilder<double>(
        key: ValueKey(panel.token),
        tween: Tween<double>(begin: 0, end: 1),
        duration: RoundSubPanelLayer.classicFadeDuration,
        curve: Curves.easeOut,
        builder: (context, value, child) => Opacity(opacity: value, child: child),
        child: Stack(
          children: [
            const ModalBarrier(dismissible: false, color: Colors.black54),
            panel.child,
          ],
        ),
      ),
    );
  }
}

/// The presenter the round handlers are given in place of `showAppDialog`.
///
/// Routing is by widget type, deliberately: a handler can build either a
/// [RoundLottieDialog] or a `PlayerAnsweredDialog` for the same event (see
/// `onPlayerPassed`), so the decision cannot live at a call site. Deciding it
/// here also means no round overlay can be missed — there is one presenter,
/// and every handler receives it.
///
/// [canPresent] is the screen's own liveness check, the same one
/// `showAppDialog` applies before pushing a route: a dialog still queued
/// behind one already showing must resolve to nothing once the screen it
/// belongs to is on its way out, rather than orphaning itself onto whatever
/// replaced it. The sub-panel path has no Navigator to enforce that for it,
/// so the check is explicit here.
///
/// [fallback] is the screen's own `showAppDialog`, used unchanged for
/// everything that is not a round overlay.
Future<void> Function({required Widget child, bool barrierDismissible})
    roundDialogPresenter(
  WidgetRef ref, {
  required bool Function() canPresent,
  required Future<void> Function({
    required Widget child,
    bool barrierDismissible,
  }) fallback,
}) {
  return ({required Widget child, bool barrierDismissible = true}) {
    if (child is RoundLottieDialog || child is PlayerAnsweredDialog) {
      if (!canPresent()) {
        return Future<void>.value();
      }
      return ref.read(roundSubPanelProvider.notifier).show(child);
    }
    return fallback(child: child, barrierDismissible: barrierDismissible);
  };
}
