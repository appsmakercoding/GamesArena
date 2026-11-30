import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'common.dart';
import 'net.dart';
import 'profile.dart';
import 'sound.dart';
import 'ui.dart';
import 'big_dice.dart';

List<Offset> _mk() {
  final r = <Offset>[];
  void a(int x, int y, int dx, int dy, int n) {
    for (var i = 0; i < n; i++) r.add(Offset(x + dx * i + .5, y + dy * i + .5));
  }
  a(1, 6, 1, 0, 5); a(6, 5, 0, -1, 6); a(7, 0, 1, 0, 2); a(8, 1, 0, 1, 5);
  a(9, 6, 1, 0, 6); a(14, 7, 0, 1, 2); a(13, 8, -1, 0, 5); a(8, 9, 0, 1, 6);
  a(7, 14, -1, 0, 2); a(6, 13, 0, -1, 5); a(5, 8, -1, 0, 6); a(0, 7, 0, -1, 2);
  return r;
}

final _path = _mk();
const _start = [0, 13, 26, 39];
const _safe = {0, 8, 13, 21, 26, 34, 39, 47};
const _dir = [Offset(-1, 0), Offset(0, -1), Offset(1, 0), Offset(0, 1)];
const _hd = [[1, 7, 1, 0], [7, 1, 0, 1], [13, 7, -1, 0], [7, 13, 0, -1]];
List<Offset> _home(int i) {
  final d = _hd[i];
  return List.generate(5, (k) => Offset(d[0] + d[2] * k + .5, d[1] + d[3] * k + .5));
}

int _abs(int pl, int p) => (_start[pl] + p) % 52;

Offset _where(int pl, int p, int t) {
  if (p < 0) {
    return Offset([0, 9, 9, 0][pl] + (t % 2 == 0 ? 2.0 : 4.0), [0, 0, 9, 9][pl] + (t < 2 ? 2.0 : 4.0));
  }
  if (p <= 50) return _path[_abs(pl, p)];
  if (p < 56) return _home(pl)[p - 51];
  return const Offset(7.5, 7.5) + _dir[pl] * .9 + Offset((t - 1.5) * .14, 0);
}

/// লুডুর রং (কোণ অনুযায়ী): উপরে-বাঁয়ে লাল, উপরে-ডানে সবুজ, নিচে-ডানে হলুদ, নিচে-বাঁয়ে নীল
const _lc = [Color(0xFFE41E1E), Color(0xFF12B21B), Color(0xFFFFC414), Color(0xFF1273E6)];
const _ln = ['লাল', 'সবুজ', 'হলুদ', 'নীল'];

class LudoPage extends StatefulWidget {
  final int n;
  final bool vsPc;
  final Net? net;
  const LudoPage(this.n, this.vsPc, {super.key, this.net});
  @override
  State<LudoPage> createState() => _LudoState();
}

class _LudoState extends State<LudoPage> with NetMix<LudoPage>, TickerProviderStateMixin {
  @override
  Net? get net => widget.net;
  bool ready = false;

  late final AnimationController pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));
  late final AnimationController mv = AnimationController(vsync: this, duration: const Duration(milliseconds: 380));
  Map<int, List<Offset>> _from = {};

  @override
  bool remote(Map a) {
    if (!ready) return false;
    if (a['t'] == 'r' && mov.isEmpty) { _roll(); return true; }
    if (a['t'] == 'm' && mov.contains(a['k'])) { _move(a['k'] as int); return true; }
    return false;
  }

  void _uRoll() {
    if (!canAct(turn) || !ready || busy || mov.isNotEmpty) return;
    emit({'t': 'r'});
    _roll();
  }

  late List<int> seats;
  late List<bool> bots;
  late List<List<int>> pos;
  int turn = 0, dice = 0;
  bool busy = false, over = false;
  List<int> mov = [];

  @override
  void initState() {
    super.initState();
    pulse.repeat(reverse: true);
    mv.value = 0;
    _init();
  }

  @override
  void dispose() {
    pulse.dispose();
    mv.dispose();
    super.dispose();
  }

  void _init() {
    // নিজের গুটি সবসময় নিচে-বাঁয়ে; বাকিরা ঘড়ির কাঁটার দিকে। অনলাইনে অতিথির ফোনে অতিথি নিচে।
    final guest = net != null && net!.seat == 1;
    seats = widget.n == 2 ? (guest ? [1, 3] : [3, 1]) : widget.n == 3 ? [3, 0, 1] : [3, 0, 1, 2];
    bots = List.generate(widget.n, (i) => widget.vsPc && i > 0);
    pos = List.generate(widget.n, (_) => List.filled(4, -1));
    turn = 0; dice = 0; busy = false; over = false; mov = [];
    _from = {};
    setState(() {});
    _auto();
  }

  void _auto() {
    if (!mounted) return;
    ready = true;
    if (bots[turn] && !over) Future.delayed(const Duration(milliseconds: 800), () { if (mounted) _roll(); });
  }

  void _roll() {
    if (busy || over || mov.isNotEmpty || !ready) return;
    ready = false;
    busy = true;
    Sfx.play('roll');
    var k = 0;
    Timer.periodic(const Duration(milliseconds: 70), (t) {
      if (!mounted) { t.cancel(); return; }
      setState(() => dice = rnd.nextInt(6) + 1);
      if (++k >= 8) {
        t.cancel();
        busy = false;
        _afterRoll();
      }
    });
  }

  void _afterRoll() {
    if (dice == 6) Sfx.play('six');
    final m = <int>[];
    for (var t = 0; t < 4; t++) {
      final p = pos[turn][t];
      if (p == -1 ? dice == 6 : p + dice <= 56) m.add(t);
    }
    if (m.isEmpty) {
      Future.delayed(const Duration(milliseconds: 700), _next);
      return;
    }
    if (bots[turn] || m.length == 1) {
      Future.delayed(const Duration(milliseconds: 500), () { if (mounted) _move(bots[turn] ? _ai(m) : m[0]); });
    } else {
      setState(() => mov = m);
      ready = true;
    }
  }

  int _ai(List<int> m) {
    int best = m[0], bs = -999;
    final pl = seats[turn];
    for (final t in m) {
      final p = pos[turn][t], np = p == -1 ? 0 : p + dice;
      var s = np.toDouble();
      if (p == -1) s += 40;
      if (np >= 51) s += 30;
      if (np <= 50 && _safe.contains(_abs(pl, np))) s += 15;
      if (np <= 50) {
        for (var j = 0; j < widget.n; j++) {
          if (j == turn) continue;
          for (final q in pos[j]) {
            if (q >= 0 && q <= 50 && _abs(seats[j], q) == _abs(pl, np) && !_safe.contains(_abs(pl, np))) s += 100;
          }
        }
      }
      if (s > bs) { bs = s.toInt(); best = t; }
    }
    return best;
  }

  int _reward() => ((widget.vsPc && turn == 0) || (net != null && net!.seat == turn)) ? 50 : 0;

  String _name(int i) {
    if (bots[i]) return widget.n == 2 ? 'কম্পিউটার' : 'কম্পিউটার ${bnNum(i)}';
    if (net != null) return i == net!.seat ? '${Profile.name} (আপনি)' : 'বন্ধু';
    if (widget.vsPc) return Profile.name;
    return 'প্লেয়ার ${bnNum(i + 1)}';
  }

  void _move(int t) {
    ready = false;
    final pl = seats[turn];
    final p = pos[turn][t];
    final np = p == -1 ? 0 : p + dice;
    var extra = dice == 6 || np == 56;
    // হেঁটে যাওয়ার রুট: প্রতিটি ঘর ধরে ধরে
    final route = <Offset>[_where(pl, p, t)];
    if (p == -1) {
      route.add(_where(pl, 0, t));
    } else {
      for (var q = p + 1; q <= np; q++) { route.add(_where(pl, q, t)); }
    }
    final seg = route.length - 1;
    final from = <int, List<Offset>>{turn * 4 + t: route};
    setState(() {
      pos[turn][t] = np;
      mov = [];
      if (np <= 50 && !_safe.contains(_abs(pl, np))) {
        for (var j = 0; j < widget.n; j++) {
          if (j == turn) continue;
          for (var u = 0; u < 4; u++) {
            final q = pos[j][u];
            if (q >= 0 && q <= 50 && _abs(seats[j], q) == _abs(pl, np)) {
              final old = _where(seats[j], q, u);
              // কাটা গুটি হাঁটা শেষ হওয়া পর্যন্ত জায়গায় থাকে, তারপর ঘরে ফেরে
              from[j * 4 + u] = [for (var z = 0; z < seg; z++) old, _where(seats[j], -1, u)];
              pos[j][u] = -1;
              extra = true;
            }
          }
        }
      }
      _from = from;
    });
    final won = pos[turn].every((e) => e == 56);
    if (won) over = true;
    mv.duration = Duration(milliseconds: math.max(380, 170 * seg));
    final total = mv.duration!.inMilliseconds;
    final per = total / math.max(1, seg);
    for (var k = 1; k <= seg; k++) {
      Future.delayed(Duration(milliseconds: (per * k).round() - 40), () { if (mounted) Sfx.play('step'); });
    }
    if (from.length > 1) {
      Future.delayed(Duration(milliseconds: total - 30), () { if (mounted) Sfx.play('capture'); });
    } else if (np == 56) {
      Future.delayed(Duration(milliseconds: total - 20), () { if (mounted) Sfx.play('home'); });
    }
    mv.forward(from: 0).then((_) {
      if (!mounted) return;
      setState(() => _from = {});
      if (won) {
        final rw = _reward();
        if (rw > 0) { Profile.addCoins(rw); Profile.addXp(20); }
        showWin(context, _name(turn), _lc[pl], net == null ? _init : () => Navigator.pop(context), reward: rw);
        return;
      }
      extra ? _auto() : _next();
    });
  }

  void _next() {
    if (!mounted) return;
    setState(() { turn = (turn + 1) % widget.n; dice = 0; });
    _auto();
  }

  void _tap(Offset o, double w) {
    if (mov.isEmpty || bots[turn] || !ready || !canAct(turn)) return;
    final u = Offset(o.dx / w * 15, o.dy / w * 15);
    for (final t in mov) {
      if ((_where(seats[turn], pos[turn][t], t) - u).distance < .9) { emit({'t': 'm', 'k': t}); _move(t); return; }
    }
  }

  // বোর্ডের বাইরে ডাইসের ঘর (রঙিন প্যানেল + সোনালি বর্ডার)
  Widget _card(int q, double w, double h) {
    final i = seats.indexOf(q);
    if (i < 0) return SizedBox(width: w, height: h);
    final col = _lc[q];
    final active = i == turn && !over;
    final canRoll = active && !bots[i] && !busy && mov.isEmpty && canAct(i);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      width: w,
      height: h,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(h * .24),
        color: darken(col, .12),
        border: Border.all(color: const Color(0xFFF1D27A), width: active ? 3 : 2),
        boxShadow: active ? [BoxShadow(color: col.withOpacity(.85), blurRadius: 18)] : const [],
      ),
      child: Opacity(
        opacity: active ? 1 : .6,
        child: BigDice(active ? dice : 0, size: h * .74, active: canRoll, color: col, rolling: busy && active, onTap: canRoll ? _uRoll : null),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: ArenaBg(
          floaters: false,
          child: SafeArea(
            child: Column(children: [
              ArenaBar('লুডু', onBack: () => Navigator.pop(context), trailing: net == null ? CircleBtn(Icons.refresh_rounded, _init) : null),
              Expanded(
                child: LayoutBuilder(builder: (_, bc) {
                  final size = (math.min(bc.maxWidth - 24, (bc.maxHeight - 60) / 1.5)).clamp(220.0, 620.0).toDouble();
                  final pw = size * .34, ph = size * .24;
                  final hint = over
                      ? ''
                      : bots[turn]
                          ? 'কম্পিউটার চাল দিচ্ছে...'
                          : mov.isNotEmpty
                              ? 'আলো জ্বলা গুটিতে ট্যাপ করুন'
                              : 'নিজের কার্ডের ডাইসে ট্যাপ করুন';
                  return Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        SizedBox(width: size, height: ph, child: Stack(children: [Align(alignment: const Alignment(-.91, 0), child: _card(0, pw, ph)), Align(alignment: const Alignment(.91, 0), child: _card(1, pw, ph))])),
                        const SizedBox(height: 10),
                        Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(size * .02),
                            boxShadow: [
                              BoxShadow(color: Colors.black.withOpacity(.5), blurRadius: 24, offset: const Offset(0, 10)),
                              BoxShadow(color: AC.violet.withOpacity(.45), blurRadius: 30),
                            ],
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(size * .02),
                            child: SizedBox(
                              width: size,
                              height: size,
                              child: GestureDetector(
                                onTapUp: (d) => _tap(d.localPosition, size),
                                child: CustomPaint(painter: _LudoPainter(pos, seats, mov, turn, pulse, mv, _from), size: Size(size, size)),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        SizedBox(width: size, height: ph, child: Stack(children: [Align(alignment: const Alignment(-.91, 0), child: _card(3, pw, ph)), Align(alignment: const Alignment(.91, 0), child: _card(2, pw, ph))])),
                        const SizedBox(height: 10),
                        Text(hint, style: const TextStyle(color: Colors.white60, fontWeight: FontWeight.w700)),
                      ]),
                    ),
                  );
                }),
              ),
            ]),
          ),
        ),
      );
}

class _P {
  final Offset o;
  final int seat;
  final bool canMove, done;
  final double lift;
  _P(this.o, this.seat, this.canMove, this.done, this.lift);
}

class _LudoPainter extends CustomPainter {
  final List<List<int>> pos;
  final List<int> seats, mov;
  final int turn;
  final Animation<double> pulse, mvA;
  final Map<int, List<Offset>> from;
  _LudoPainter(this.pos, this.seats, this.mov, this.turn, this.pulse, this.mvA, this.from)
      : super(repaint: Listenable.merge([pulse, mvA]));

  RRect _r(double x, double y, double w, double h, double r) =>
      RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), Radius.circular(r));

  Path _star(Offset o, double ro, double ri) {
    final p = Path();
    for (var i = 0; i < 10; i++) {
      final a = -math.pi / 2 + i * math.pi / 5;
      final r = i.isEven ? ro : ri;
      final x = o.dx + r * math.cos(a), y = o.dy + r * math.sin(a);
      if (i == 0) {
        p.moveTo(x, y);
      } else {
        p.lineTo(x, y);
      }
    }
    p.close();
    return p;
  }

  // মাঝের স্টারের দিকে তাক করা তীর
  void _arrow(Canvas c, Offset o, Offset d, Color col) {
    final n = Offset(-d.dy, d.dx);
    Offset q(double a, double b) => Offset(o.dx + d.dx * a + n.dx * b, o.dy + d.dy * a + n.dy * b);
    final p = Path()
      ..moveTo(q(.4, 0).dx, q(.4, 0).dy)
      ..lineTo(q(.02, .34).dx, q(.02, .34).dy)
      ..lineTo(q(.02, .14).dx, q(.02, .14).dy)
      ..lineTo(q(-.38, .14).dx, q(-.38, .14).dy)
      ..lineTo(q(-.38, -.14).dx, q(-.38, -.14).dy)
      ..lineTo(q(.02, -.14).dx, q(.02, -.14).dy)
      ..lineTo(q(.02, -.34).dx, q(.02, -.34).dy)
      ..close();
    c.drawPath(p, Paint()..color = lighten(col, .55));
    c.drawPath(
        p,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = .07
          ..strokeJoin = StrokeJoin.round
          ..color = darken(col, .1));
  }

  @override
  void paint(Canvas c, Size s) {
    c.scale(s.width / 15);
    c.drawRect(const Rect.fromLTWH(0, 0, 15, 15), Paint()..color = const Color(0xFF0B1F55));

    // হোম জোন: সমতল রঙ, ডাইসের মতো সাদা প্যানেল, ভেতরে চার খোপ
    for (var i = 0; i < 4; i++) {
      final ox = [0, 9, 9, 0][i].toDouble(), oy = [0, 0, 9, 9][i].toDouble();
      final col = _lc[i];
      final present = seats.contains(i);
      final rr = _r(ox + .1, oy + .1, 5.8, 5.8, .18);
      c.drawRRect(rr, Paint()..color = col);
      final panel = _r(ox + .9, oy + .9, 4.2, 4.2, 1.0);
      c.drawRRect(panel.shift(const Offset(0, .14)), Paint()..color = darken(col, .25));
      c.drawRRect(
          panel,
          Paint()
            ..shader = const LinearGradient(colors: [Color(0xFFFFFFFF), Color(0xFFDDE1EA)], begin: Alignment.topCenter, end: Alignment.bottomCenter)
                .createShader(panel.outerRect));
      c.drawRRect(
          panel,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = .04
            ..color = const Color(0xFFE6C877));
      for (var t = 0; t < 4; t++) {
        final o = _where(i, -1, t);
        const wr = .78;
        c.drawCircle(o.translate(0, .05), wr, Paint()..color = Colors.black.withOpacity(.22));
        c.drawCircle(
            o,
            wr,
            Paint()
              ..shader = RadialGradient(center: const Alignment(-.3, -.4), colors: [lighten(col, .12), darken(col, .18)])
                  .createShader(Rect.fromCircle(center: o, radius: wr)));
        c.drawCircle(
            o,
            wr,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = .05
              ..color = const Color(0xFFB9BEC9));
      }
      if (!present) c.drawRRect(rr, Paint()..color = Colors.black.withOpacity(.32));
      if (present && seats.isNotEmpty && seats[turn] == i) {
        c.drawRRect(
            rr,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = .16
              ..color = Colors.white.withOpacity(.45 + .55 * pulse.value));
      }
    }

    // পথের ঘর: সাদা ঘর, কালো সরু দাগ
    final grid = Paint()
      ..color = const Color(0xFF111111)
      ..style = PaintingStyle.stroke
      ..strokeWidth = .03;
    const safeOwner = <int, int>{8: 1, 21: 2, 34: 3, 47: 0};
    for (var i = 0; i < 52; i++) {
      final o = _path[i];
      final r = Rect.fromLTWH(o.dx - .5, o.dy - .5, 1, 1);
      final sc = _start.indexOf(i);
      c.drawRect(r, Paint()..color = sc >= 0 ? _lc[sc] : Colors.white);
      c.drawRect(r, grid);
      if (sc < 0 && _safe.contains(i)) {
        final st = _star(o, .36, .16);
        c.drawPath(st, Paint()..color = _lc[safeOwner[i] ?? 0]);
        c.drawPath(
            st,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = .04
              ..strokeJoin = StrokeJoin.round
              ..color = Colors.black.withOpacity(.7));
      }
    }
    for (var i = 0; i < 4; i++) {
      final idx = (_start[i] + 50) % 52;
      _arrow(c, _path[idx], Offset(_hd[i][2].toDouble(), _hd[i][3].toDouble()), _lc[i]);
    }
    for (var i = 0; i < 4; i++) {
      for (final o in _home(i)) {
        final r = Rect.fromLTWH(o.dx - .5, o.dy - .5, 1, 1);
        c.drawRect(r, Paint()..color = _lc[i]);
        c.drawRect(r, grid);
      }
    }

    // মাঝের ত্রিভুজ ও স্টার
    const ctr = Offset(7.5, 7.5);
    const tri = [
      [Offset(6, 6), Offset(6, 9)], [Offset(6, 6), Offset(9, 6)],
      [Offset(9, 6), Offset(9, 9)], [Offset(6, 9), Offset(9, 9)],
    ];
    for (var i = 0; i < 4; i++) {
      final path = Path()
        ..moveTo(tri[i][0].dx, tri[i][0].dy)
        ..lineTo(tri[i][1].dx, tri[i][1].dy)
        ..lineTo(ctr.dx, ctr.dy)
        ..close();
      c.drawPath(path, Paint()..color = _lc[i]);
    }
    c.drawCircle(ctr, .6, Paint()..color = Colors.white);
    c.drawCircle(
        ctr,
        .6,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = .06
          ..color = const Color(0xFF0A0A2A));
    c.drawPath(_star(ctr, .45, .2), Paint()..color = const Color(0xFF0A0A2A));

    // গুটি
    final ps = <_P>[];
    for (var i = 0; i < seats.length; i++) {
      for (var t = 0; t < 4; t++) {
        final p = pos[i][t];
        var target = _where(seats[i], p, t);
        if (p >= 0 && p < 56) target += Offset((t % 2 - .5) * .22, (t ~/ 2 - .5) * .22);
        var o = target;
        var lift = 0.0;
        final a = from[i * 4 + t];
        if (a != null) {
          final segs = a.length - 1;
          final f = (mvA.value * segs).clamp(0.0, segs.toDouble()).toDouble();
          final idx = math.min(f.floor(), segs - 1);
          final local = f - idx;
          final e = segs == 1 ? Curves.easeInOut.transform(local) : local;
          o = Offset.lerp(a[idx], a[idx + 1], e)!;
          lift = a[idx] == a[idx + 1] ? 0.0 : math.sin(math.pi * local) * (segs == 1 ? .7 : .35);
        }
        final can = i == turn && mov.contains(t);
        if (can) lift = pulse.value * .22;
        ps.add(_P(o, seats[i], can, p == 56, lift));
      }
    }
    ps.sort((a, b) => a.o.dy.compareTo(b.o.dy));
    for (final p in ps) {
      _pin(c, p);
    }
    c.drawRRect(
        _r(.04, .04, 14.92, 14.92, .3),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = .08
          ..color = const Color(0xFFD9B25A));
  }

  // ক্লাসিক লুডু গুটি: গোল মাথা, সরু গলা, চওড়া গোড়া
  void _pin(Canvas c, _P p) {
    final col = _lc[p.seat];
    final k = p.done ? .62 : 1.0;
    final x = p.o.dx;
    final gy = p.o.dy + .36 * k;
    c.drawOval(Rect.fromCenter(center: Offset(x, gy + .03), width: .95 * k, height: .3 * k), Paint()..color = Colors.black.withOpacity(.3));
    if (p.canMove) {
      c.drawOval(
          Rect.fromCenter(center: Offset(x, gy), width: (1.15 + .35 * pulse.value) * k, height: (.55 + .15 * pulse.value) * k),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = .12
            ..color = Colors.white);
    }
    final y = p.o.dy - p.lift * k;
    final gb = y + .36 * k;
    c.drawOval(Rect.fromCenter(center: Offset(x, gb), width: .84 * k, height: .26 * k), Paint()..color = darken(col, .3));
    final body = Path()
      ..moveTo(x - .34 * k, gb)
      ..quadraticBezierTo(x - .1 * k, gb - .16 * k, x - .1 * k, y - .08 * k)
      ..lineTo(x + .1 * k, y - .08 * k)
      ..quadraticBezierTo(x + .1 * k, gb - .16 * k, x + .34 * k, gb)
      ..close();
    c.drawPath(body, Paint()..shader = LinearGradient(colors: [lighten(col, .35), col, darken(col, .25)]).createShader(body.getBounds()));
    c.drawPath(
        body,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = .05 * k
          ..strokeJoin = StrokeJoin.round
          ..color = darken(col, .4));
    c.drawOval(Rect.fromCenter(center: Offset(x, y - .08 * k), width: .38 * k, height: .12 * k), Paint()..color = lighten(col, .25));
    final hc = Offset(x, y - .28 * k);
    final hr = .2 * k;
    c.drawCircle(
        hc,
        hr,
        Paint()
          ..shader = RadialGradient(center: const Alignment(-.4, -.5), radius: 1.0, colors: [lighten(col, .7), col, darken(col, .3)], stops: const [0, .45, 1])
              .createShader(Rect.fromCircle(center: hc, radius: hr)));
    c.drawCircle(
        hc,
        hr,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = .04 * k
          ..color = darken(col, .4));
    c.drawCircle(hc.translate(-hr * .35, -hr * .4), hr * .2, Paint()..color = Colors.white.withOpacity(.85));
  }

  @override
  bool shouldRepaint(covariant _LudoPainter old) => true;
}
