import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'common.dart';
import 'net.dart';
import 'game_ui.dart';
import 'gutti.dart';
import 'ui.dart';

final GBoard _g = sixteenBoard();

/// ১৬ গুটি (ষোল গুটি): ৫×৫ গ্রিড + দুই ত্রিভুজ, ৩৭ পয়েন্ট
class SixteenPage extends StatefulWidget {
  final bool vsPc;
  final Net? net;
  const SixteenPage(this.vsPc, {super.key, this.net});
  @override
  State<SixteenPage> createState() => _SixState();
}

class _SixState extends State<SixteenPage> with NetMix<SixteenPage>, SingleTickerProviderStateMixin {
  @override
  Net? get net => widget.net;
  @override
  bool remote(Map a) { _tap(a['i'] as int, true); return true; }

  late final AnimationController mv = AnimationController(vsync: this, duration: const Duration(milliseconds: 260), value: 1);
  int mFrom = -1, mTo = -1, ghost = -1, ghostV = 0;

  late List<int> b;
  int turn = 0, sel = -1, forced = -1;
  bool over = false;
  List<List<int>> tg = [];
  static const red = Color(0xFFE53935), blue = Color(0xFF1E40C8);

  bool get bot => widget.vsPc && turn == 1;
  bool get flip => net != null && net!.seat == 1;
  List<bool> get bots => [false, widget.vsPc];
  String nm(int i) => playerName(i, n: 2, bots: bots, vsPc: widget.vsPc, net: net);
  // প্লেয়ার ১ = নীল (নিচে), প্লেয়ার ২ = লাল (উপরে)
  Color pc(int p) => p == 0 ? blue : red;
  int left(int p) => b.where((e) => e == p + 1).length;
  int score(int p) => 16 - left(1 - p);

  @override
  void initState() {
    super.initState();
    _init();
  }

  @override
  void dispose() {
    mv.dispose();
    super.dispose();
  }

  void _init() {
    b = List.filled(37, 0);
    for (var i = 0; i < 10; i++) { b[i] = 2; }       // উপরের দুই সারি
    for (var i = 25; i <= 30; i++) { b[i] = 2; }     // উপরের ত্রিভুজ
    for (var i = 15; i < 25; i++) { b[i] = 1; }      // নিচের দুই সারি
    for (var i = 31; i <= 36; i++) { b[i] = 1; }     // নিচের ত্রিভুজ
    turn = 0; sel = -1; forced = -1; over = false; tg = [];
    mFrom = mTo = ghost = -1;
    mv.value = 1;
    setState(() {});
  }

  List<List<int>> _all() {
    final r = <List<int>>[];
    for (var i = 0; i < b.length; i++) {
      if (b[i] != turn + 1 || (forced >= 0 && i != forced)) continue;
      for (final m in movesG(_g, b, i, steps: forced < 0)) { r.add([i, ...m]); }
    }
    return r;
  }

  void _tap(int i, [bool rem = false]) {
    if (over || bot) return;
    if (!rem) { if (!canAct(turn)) return; emit({'i': i}); }
    if (sel >= 0) {
      final m = tg.where((e) => e[0] == i);
      if (m.isNotEmpty) { _move(sel, i, m.first[1]); return; }
    }
    if (b[i] == turn + 1 && (forced < 0 || forced == i)) {
      setState(() { sel = i; tg = movesG(_g, b, i, steps: forced < 0); });
    }
  }

  void _move(int f, int t, int cap) {
    mFrom = f; mTo = t; ghost = cap; ghostV = cap >= 0 ? b[cap] : 0;
    setState(() { b[t] = b[f]; b[f] = 0; if (cap >= 0) b[cap] = 0; sel = -1; tg = []; });
    mv.forward(from: 0);
    if (cap >= 0 && movesG(_g, b, t, steps: false).isNotEmpty) {
      forced = t;
      if (!bot) setState(() { sel = t; tg = movesG(_g, b, t, steps: false); });
      _bot();
      return;
    }
    forced = -1;
    setState(() => turn = 1 - turn);
    if (_all().isEmpty) {
      over = true;
      final wi = 1 - turn;
      final rw = giveWinReward(vsPc: widget.vsPc, turn: wi, net: net);
      showWin(context, nm(wi), pc(wi), net == null ? _init : () => Navigator.pop(context), reward: rw);
      return;
    }
    _bot();
  }

  void _bot() {
    if (!bot || over) return;
    Future.delayed(const Duration(milliseconds: 700), () {
      if (!mounted || over || !bot) return;
      final a = _all();
      if (a.isEmpty) return;
      final caps = a.where((e) => e[3] >= 0).toList();
      final l = caps.isNotEmpty ? caps : a;
      final m = l[rnd.nextInt(l.length)];
      _move(m[0], m[1], m[2]);
    });
  }

  Widget _round(IconData ic, VoidCallback on) => GestureDetector(
        onTap: on,
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withOpacity(.9), boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 6)]),
          child: Icon(ic, color: blue),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final me = flip ? 1 : 0, op = 1 - me;
    return Scaffold(
      body: WoodBg(
        child: SafeArea(
          child: LayoutBuilder(builder: (_, bc) {
            final bw = math.min(bc.maxWidth - 28, (bc.maxHeight - 80 * 2 - 70) * _g.w / _g.h).clamp(220.0, 800.0).toDouble();
            final bh = bw * _g.h / _g.w;
            return Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Row(children: [
                    _round(Icons.arrow_back_rounded, () => Navigator.pop(context)),
                    const SizedBox(width: 8),
                    Expanded(child: WoodPlate(name: nm(op), sub: 'গুটি: ${bnNum(left(op))}', score: 'স্কোর: ${bnNum(score(op))}', color: pc(op), active: turn == op && !over)),
                    const SizedBox(width: 8),
                    net == null ? _round(Icons.refresh_rounded, _init) : const SizedBox(width: 44),
                  ]),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: bw,
                    height: bh,
                    child: GestureDetector(
                      onTapUp: (d) {
                        var u = Offset(d.localPosition.dx / bw * _g.w, d.localPosition.dy / bh * _g.h);
                        if (flip) u = Offset(_g.w - u.dx, _g.h - u.dy);
                        final i = _g.nearest(u);
                        if (i >= 0) _tap(i);
                      },
                      child: CustomPaint(
                        painter: GraphPainter(_g, b, sel, tg, {1: blue, 2: red}, mv, theme: 0, mFrom: mFrom, mTo: mTo, ghost: ghost, ghostV: ghostV, flip: flip, rad: .2),
                        size: Size(bw, bh),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  WoodPlate(name: nm(me), sub: 'গুটি: ${bnNum(left(me))}', score: 'স্কোর: ${bnNum(score(me))}', color: pc(me), active: turn == me && !over),
                  const SizedBox(height: 6),
                  Text(forced >= 0 ? 'আবার লাফ দিন!' : 'গুটি বেছে নিন, তারপর সবুজ ঘরে ট্যাপ করুন', style: const TextStyle(color: Color(0xFF5A3410), fontWeight: FontWeight.w800)),
                ]),
              ),
            );
          }),
        ),
      ),
    );
  }
}
