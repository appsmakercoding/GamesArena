import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'common.dart';
import 'games.dart';
import 'net.dart';
import 'game_ui.dart';
import 'gutti.dart';
import 'ui.dart';

final GBoard _g = morrisBoard();

/// ১২ গুটি (টুয়েলভ মেন'স মরিস): গুটি বসানো → চালানো → তিন গুটির সারি (মিল) হলে বিপক্ষের গুটি সরানো
class MorrisPage extends StatefulWidget {
  final GameInfo g;
  final bool vsPc;
  final Net? net;
  const MorrisPage(this.g, this.vsPc, {super.key, this.net});
  @override
  State<MorrisPage> createState() => _MorState();
}

class _MorState extends State<MorrisPage> with NetMix<MorrisPage>, SingleTickerProviderStateMixin {
  @override
  Net? get net => widget.net;
  @override
  bool remote(Map a) { _tap(a['i'] as int, true); return true; }

  late final AnimationController mv = AnimationController(vsync: this, duration: const Duration(milliseconds: 260), value: 1);
  int mFrom = -1, mTo = -1, ghost = -1, ghostV = 0;

  late List<int> b;
  List<int> hand = [12, 12];
  int turn = 0, sel = -1;
  bool over = false, pending = false; // pending = মিল হয়েছে, এখন বিপক্ষের গুটি সরাতে হবে
  List<int> tg = [];
  static const yellow = Color(0xFFF5C518), dark = Color(0xFF2B3440);

  bool get bot => widget.vsPc && turn == 1;
  List<bool> get bots => [false, widget.vsPc];
  String nm(int i) => playerName(i, n: 2, bots: bots, vsPc: widget.vsPc, net: net);
  Color pc(int p) => p == 0 ? yellow : dark;
  int cnt(int p) => b.where((e) => e == p + 1).length + hand[p];
  bool get placing => hand[turn] > 0;
  bool fly(int p) => hand[0] == 0 && hand[1] == 0 && cnt(p) == 3;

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
    b = List.filled(24, 0);
    hand = [12, 12];
    turn = 0; sel = -1; over = false; pending = false; tg = [];
    mFrom = mTo = ghost = -1;
    mv.value = 1;
    setState(() {});
  }

  bool _mill(int i, List<int> bb, int p) => _g.lines.any((l) => l.contains(i) && l.every((k) => bb[k] == p + 1));
  bool _inMill(int i) => _mill(i, b, b[i] - 1);

  List<int> _removable() {
    final opp = 1 - turn;
    final all = [for (var i = 0; i < 24; i++) if (b[i] == opp + 1) i];
    final free = all.where((i) => !_inMill(i)).toList();
    return free.isNotEmpty ? free : all;
  }

  List<int> _movesOf(int i) {
    final p = b[i] - 1;
    if (fly(p)) return [for (var k = 0; k < 24; k++) if (b[k] == 0) k];
    return _g.adj[i].where((k) => b[k] == 0).toList();
  }

  bool _hasMoves(int p) {
    for (var i = 0; i < 24; i++) {
      if (b[i] == p + 1 && _movesOf(i).isNotEmpty) return true;
    }
    return false;
  }

  void _tap(int i, [bool rem = false]) {
    if (over || bot) return;
    if (!rem) { if (!canAct(turn)) return; emit({'i': i}); }
    if (pending) { if (_removable().contains(i)) _remove(i); return; }
    if (placing) { if (b[i] == 0) _place(i); return; }
    if (sel >= 0 && tg.contains(i)) { _moveP(sel, i); return; }
    if (b[i] == turn + 1) setState(() { sel = i; tg = _movesOf(i); });
  }

  void _afterAction(int i) {
    if (_mill(i, b, turn) && _removable().isNotEmpty) {
      setState(() => pending = true);
      _bot();
    } else {
      _next();
    }
  }

  void _place(int i) {
    mFrom = -1; mTo = i; ghost = -1;
    setState(() { b[i] = turn + 1; hand[turn]--; sel = -1; tg = []; });
    _afterAction(i);
  }

  void _moveP(int f, int t) {
    mFrom = f; mTo = t; ghost = -1;
    setState(() { b[t] = b[f]; b[f] = 0; sel = -1; tg = []; });
    mv.forward(from: 0);
    _afterAction(t);
  }

  void _remove(int i) {
    mFrom = -1; mTo = -1; ghost = i; ghostV = b[i];
    setState(() { b[i] = 0; pending = false; });
    mv.forward(from: 0);
    _next();
  }

  void _win(int wi) {
    over = true;
    final rw = giveWinReward(vsPc: widget.vsPc, turn: wi, net: net);
    showWin(context, nm(wi), pc(wi), net == null ? _init : () => Navigator.pop(context), reward: rw);
  }

  void _next() {
    setState(() { turn = 1 - turn; sel = -1; tg = []; });
    if (cnt(turn) < 3) { _win(1 - turn); return; }
    if (hand[0] == 0 && hand[1] == 0) {
      if (b.every((e) => e != 0)) {
        over = true;
        showDialog(
          context: context,
          builder: (c) => AlertDialog(
            backgroundColor: const Color(0xFF1B1140),
            title: const Text('🤝 ড্র', textAlign: TextAlign.center),
            content: const Text('বোর্ড ভরে গেছে, কেউ চাল দিতে পারছে না।', textAlign: TextAlign.center),
            actions: [FilledButton(onPressed: () { Navigator.pop(c); if (net == null) { _init(); } else { Navigator.pop(context); } }, child: const Text('আবার খেলুন'))],
          ),
        );
        return;
      }
      if (!_hasMoves(turn)) { _win(1 - turn); return; }
    }
    _bot();
  }

  // ── কম্পিউটার ──
  int _threat(int i) {
    // i নম্বর গুটির আশেপাশে বিপক্ষের কতগুলো প্রায়-মিল লাইন আছে
    var n = 0;
    final p = b[i];
    for (final l in _g.lines) {
      if (!l.contains(i)) continue;
      final own = l.where((k) => b[k] == p).length;
      final empty = l.where((k) => b[k] == 0).length;
      if (own == 2 && empty == 1) n += 2;
      if (own == 1 && empty == 2) n += 1;
    }
    return n;
  }

  int _botPlace() {
    final me = turn, empties = [for (var i = 0; i < 24; i++) if (b[i] == 0) i];
    for (final e in empties) {
      final t = [...b]..[e] = me + 1;
      if (_mill(e, t, me)) return e;
    }
    for (final e in empties) {
      final t = [...b]..[e] = 2 - me;
      if (_mill(e, t, 1 - me)) return e;
    }
    empties.shuffle(rnd);
    empties.sort((x, y) => _g.adj[y].length.compareTo(_g.adj[x].length));
    return empties.first;
  }

  List<int>? _botMove() {
    final me = turn;
    final all = <List<int>>[];
    for (var i = 0; i < 24; i++) {
      if (b[i] != me + 1) continue;
      for (final t in _movesOf(i)) { all.add([i, t]); }
    }
    if (all.isEmpty) return null;
    for (final m in all) {
      final t = [...b]..[m[0]] = 0;
      t[m[1]] = me + 1;
      if (_mill(m[1], t, me)) return m;
    }
    for (final m in all) {
      final t = [...b]..[m[1]] = 2 - me;
      if (_mill(m[1], t, 1 - me)) return m;
    }
    return all[rnd.nextInt(all.length)];
  }

  void _bot() {
    if (!bot || over) return;
    Future.delayed(const Duration(milliseconds: 750), () {
      if (!mounted || over || !bot) return;
      if (pending) {
        final r = _removable()..sort((x, y) => _threat(y).compareTo(_threat(x)));
        _remove(r.first);
        return;
      }
      if (hand[turn] > 0) { _place(_botPlace()); return; }
      final m = _botMove();
      if (m != null) _moveP(m[0], m[1]);
    });
  }

  String get status {
    if (over) return 'খেলা শেষ';
    if (pending) return '${nm(turn)}: বিপক্ষের একটি গুটি সরান';
    if (placing) return '${nm(turn)} এর চাল — গুটি বসান';
    return '${nm(turn)} এর চাল';
  }

  @override
  Widget build(BuildContext context) {
    final me = (net != null && net!.seat == 1) ? 1 : 0, op = 1 - me;
    final hl = pending && !bot ? _removable() : <int>[];
    return Scaffold(
      body: SlateBg(
        child: SafeArea(
          child: LayoutBuilder(builder: (_, bc) {
            final bw = math.min(bc.maxWidth - 36, bc.maxHeight - 360).clamp(220.0, 700.0).toDouble();
            return Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  ArenaBar(widget.g.bn, onBack: () => Navigator.pop(context), trailing: net == null ? CircleBtn(Icons.refresh_rounded, _init) : null),
                  SlatePill(name: nm(op), score: 'গুটি ${bnNum(cnt(op))}', color: pc(op), active: turn == op && !over),
                  const SizedBox(height: 8),
                  RemainRow(color: pc(op), count: hand[op]),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                    decoration: BoxDecoration(borderRadius: BorderRadius.circular(24), color: const Color(0xFF4A5560), border: Border.all(color: pending ? const Color(0xFFFF3B4E) : AC.gold.withOpacity(.5))),
                    child: Text(status, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w900)),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: bw,
                    height: bw,
                    child: GestureDetector(
                      onTapUp: (d) {
                        final i = _g.nearest(Offset(d.localPosition.dx / bw * _g.w, d.localPosition.dy / bw * _g.h), max: .5);
                        if (i >= 0) _tap(i);
                      },
                      child: CustomPaint(
                        painter: GraphPainter(_g, b, sel, [for (final t in tg) [t, -1]], {1: yellow, 2: dark}, mv,
                            theme: 1, mFrom: mFrom, mTo: mTo, ghost: ghost, ghostV: ghostV, rad: .35, hl: hl),
                        size: Size(bw, bw),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  RemainRow(color: pc(me), count: hand[me]),
                  const SizedBox(height: 8),
                  SlatePill(name: nm(me), score: 'গুটি ${bnNum(cnt(me))}', color: pc(me), active: turn == me && !over),
                  const SizedBox(height: 8),
                  const Text('৩টি গুটি এক সারিতে আনলে বিপক্ষের একটি গুটি সরানো যায়। ৩টি গুটি বাকি থাকলে যেকোনো ফাঁকা ঘরে উড়ে যেতে পারবেন।',
                      textAlign: TextAlign.center, style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w600, fontSize: 12)),
                ]),
              ),
            );
          }),
        ),
      ),
    );
  }
}
