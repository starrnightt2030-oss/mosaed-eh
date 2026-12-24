import 'dart:math';

import 'package:material_ui/material_ui.dart';

import 'theme.dart';

/// Shrinks a little under the finger.
class Press extends StatefulWidget {
  const Press({super.key, required this.child});
  final Widget child;

  @override
  State<Press> createState() => _PressState();
}

class _PressState extends State<Press> {
  var _down = false;

  void _set(bool down) => setState(() => _down = down);

  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: (_) => _set(true),
    onPointerUp: (_) => _set(false),
    onPointerCancel: (_) => _set(false),
    child: AnimatedScale(
      scale: _down && !MediaQuery.disableAnimationsOf(context) ? .97 : 1,
      duration: const Duration(milliseconds: 110),
      curve: Curves.easeOut,
      child: widget.child,
    ),
  );
}

/// A green light that sweeps over a picture while it is being read.
class ScanBeam extends StatefulWidget {
  const ScanBeam({super.key});

  @override
  State<ScanBeam> createState() => _ScanBeamState();
}

class _ScanBeamState extends State<ScanBeam>
    with SingleTickerProviderStateMixin {
  late final _move = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _move.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _move,
    builder: (_, _) => Align(
      alignment: Alignment(0, Curves.easeInOut.transform(_move.value) * 2 - 1),
      child: Container(
        height: 44,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              live.withValues(alpha: 0),
              live.withValues(alpha: .45),
              live,
              live.withValues(alpha: .45),
              live.withValues(alpha: 0),
            ],
            stops: const [0, .44, .5, .56, 1],
          ),
        ),
      ),
    ),
  );
}

/// One burst of paper over [child].
class Confetti extends StatefulWidget {
  const Confetti({super.key, required this.child, this.on = true});
  final Widget child;
  final bool on;

  @override
  State<Confetti> createState() => _ConfettiState();
}

class _ConfettiState extends State<Confetti>
    with SingleTickerProviderStateMixin {
  late final _fall = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3200),
  );
  var _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started || !widget.on || MediaQuery.disableAnimationsOf(context)) {
      return;
    }
    _started = true;
    _fall.forward();
  }

  @override
  void dispose() {
    _fall.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      widget.child,
      Positioned.fill(
        child: IgnorePointer(child: CustomPaint(painter: _Paper(_fall))),
      ),
    ],
  );
}

class _Paper extends CustomPainter {
  _Paper(this.fall) : super(repaint: fall);
  final Animation<double> fall;

  static const _colors = [amber, live, Colors.white, mint, green];

  @override
  void paint(Canvas canvas, Size size) {
    if (!fall.isAnimating) return;
    final t = fall.value * 3.2;
    final random = Random(7);
    for (var i = 0; i < 90; i++) {
      final side = i.isEven ? 0.0 : 1.0;
      final speed = 260 + random.nextDouble() * 520;
      final angle =
          -pi / 2 + (side == 0 ? 1 : -1) * (.1 + random.nextDouble() * .75);
      final spin = random.nextDouble() * 9;
      final w = 6 + random.nextDouble() * 6;
      // Thrown up from both sides, then slowed by the air as it falls.
      final slowed = (1 - exp(-1.4 * t)) / 1.4;
      final x = side * size.width + cos(angle) * speed * slowed;
      final y =
          size.height * .55 + sin(angle) * speed * 1.5 * slowed + 95 * t * t;
      canvas
        ..save()
        ..translate(x, y)
        ..rotate(spin + t * (2 + spin / 3))
        ..scale(1, cos(t * 6 + spin).abs() * .8 + .2)
        ..drawRRect(
          RRect.fromLTRBR(
            -w / 2,
            -w / 3,
            w / 2,
            w / 3,
            const Radius.circular(2),
          ),
          Paint()
            ..color = _colors[i % _colors.length].withValues(
              alpha: ((3.2 - t) / .8).clamp(0, 1),
            ),
        )
        ..restore();
    }
  }

  @override
  bool shouldRepaint(_Paper old) => old.fall != fall;
}
