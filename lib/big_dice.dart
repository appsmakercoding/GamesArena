import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';

/// বড় ও সুন্দর ডাইস (ছক্কা)।
/// রোল হলে ঘোরে ও মুখ বদলায়, চাল থাকলে জ্বলজ্বল করে, ট্যাপ করলে onTap চলে।
class BigDice extends StatefulWidget {
  final int value; // 0 = এখনো ফেলা হয়নি
  final double size;
  final bool active, rolling;
  final Color color;
  final VoidCallback? onTap;
  const BigDice(this.value,
      {super.key, required this.size, this.active = false, this.rolling = false, required this.color, this.onTap});

  @override
  State<BigDice> createState() => _BigDiceState();
}

class _BigDiceState extends State<BigDice> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 700));
  final _rnd = math.Random();
  Timer? _t;
  int _shown = 0;

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(covariant BigDice old) {
    super.didUpdateWidget(old);
    _sync();
  }

  void _sync() {
    _t?.cancel();
    if (widget.rolling) {
      _t = Timer.periodic(const Duration(milliseconds: 70), (_) {
        if (mounted) setState(() => _shown = 1 + _rnd.nextInt(6));
      });
    } else {
      _shown = widget.value;
    }
    if (widget.active || widget.rolling) {
      if (!_c.isAnimating) _c.repeat(reverse: true);
    } else {
      _c.stop();
    }
  }

  @override
  void dispose() {
    _t?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    return AnimatedBuilder(
      animation: _c,
      builder: (_, __) {
        final angle = widget.rolling ? math.sin(_c.value * math.pi * 2) * .35 : 0.0;
        final scale = widget.active ? 1 + .06 * _c.value : 1.0;
        return GestureDetector(
          onTap: widget.onTap,
          child: Transform.rotate(
            angle: angle,
            child: Transform.scale(
              scale: scale,
              child: Container(
                width: s,
                height: s,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(s * .2),
                  gradient: const LinearGradient(
                      begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFFFFFFF), Color(0xFFDDE1EA)]),
                  border: Border.all(color: widget.color.withOpacity(.9), width: s * .045),
                  boxShadow: [
                    BoxShadow(color: Colors.black.withOpacity(.4), offset: Offset(0, s * .07), blurRadius: s * .08),
                    if (widget.active) BoxShadow(color: widget.color.withOpacity(.9), blurRadius: s * (.25 + .2 * _c.value)),
                  ],
                ),
                child: CustomPaint(painter: _Pips(_shown)),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _Pips extends CustomPainter {
  final int n;
  _Pips(this.n);
  static const _g = {
    1: [4], 2: [0, 8], 3: [0, 4, 8], 4: [0, 2, 6, 8], 5: [0, 2, 4, 6, 8], 6: [0, 2, 3, 5, 6, 8],
  };

  @override
  void paint(Canvas c, Size s) {
    final p = Paint()..color = const Color(0xFF151515);
    final r = s.width * .085;
    for (final i in _g[n] ?? const <int>[]) {
      final o = Offset(s.width * (.25 + .25 * (i % 3)), s.height * (.25 + .25 * (i ~/ 3)));
      c.drawCircle(o, r, p);
      c.drawCircle(o.translate(-r * .3, -r * .3), r * .3, Paint()..color = Colors.white.withOpacity(.25));
    }
  }

  @override
  bool shouldRepaint(covariant _Pips old) => old.n != n;
}
