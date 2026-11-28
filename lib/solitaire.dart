import 'dart:async';
import 'package:flutter/material.dart';
import 'cards.dart';
import 'common.dart';
import 'profile.dart';
import 'ui.dart';

class SolitairePage extends StatefulWidget {
  const SolitairePage({super.key});
  @override
  State<SolitairePage> createState() => _SolState();
}

class _Snap {
  final List<PC> stock, waste;
  final List<List<PC>> found, tab;
  final List<int> up;
  final int score, moves;
  _Snap(this.stock, this.waste, this.found, this.tab, this.up, this.score, this.moves);
}

class _SolState extends State<SolitairePage> {
  List<PC> stock = [], waste = [];
  List<List<PC>> found = [[], [], [], []], tab = [];
  List<int> up = [];
  List<_Snap> hist = [];
  int sc = -1, si = 0; // source: 0-6 tableau, 7 waste
  int score = 0, moves = 0, secs = 0;
  bool won = false;
  int hSrc = -1, hIdx = 0, hDst = -1; // hint: src 0-6 tab, 7 waste, 8 stock | dst 0-6 tab, 10+suit foundation
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _init();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && !won) setState(() => secs++);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _init() {
    final d = [for (var s = 0; s < 4; s++) for (var r = 1; r <= 13; r++) PC(s, r)]..shuffle(rnd);
    tab = List.generate(7, (i) => d.sublist(i * (i + 1) ~/ 2, (i + 1) * (i + 2) ~/ 2));
    stock = d.sublist(28);
    waste = []; found = [[], [], [], []]; up = List.filled(7, 1); sc = -1;
    score = 0; moves = 0; secs = 0; won = false; hist = []; hSrc = -1;
    setState(() {});
  }

  void _snap() {
    hist.add(_Snap(List.of(stock), List.of(waste), [for (final f in found) List.of(f)], [for (final t in tab) List.of(t)], List.of(up), score, moves));
    if (hist.length > 300) hist.removeAt(0);
  }

  void _undo() {
    if (hist.isEmpty || won) return;
    final s = hist.removeLast();
    setState(() {
      stock = s.stock; waste = s.waste; found = s.found; tab = s.tab; up = s.up;
      score = s.score; moves = s.moves; sc = -1; hSrc = -1;
    });
  }

  bool _canTab(PC c, int i) => tab[i].isEmpty ? c.r == 13 : isRed(tab[i].last.s) != isRed(c.s) && tab[i].last.r == c.r + 1;
  bool _canFound(PC c) => found[c.s].isEmpty ? c.r == 1 : found[c.s].last.r == c.r - 1;
  List<PC> _sel() => sc == 7 ? [waste.last] : tab[sc].sublist(si);

  void _remove(int n) {
    if (sc == 7) {
      waste.removeLast();
    } else {
      tab[sc].removeRange(tab[sc].length - n, tab[sc].length);
      up[sc] -= n;
      if (up[sc] <= 0 && tab[sc].isNotEmpty) { up[sc] = 1; score += 5; }
    }
    sc = -1;
  }

  bool _toTab(int i) {
    if (sc < 0 || sc == i) return false;
    final cs = _sel();
    if (!_canTab(cs.first, i)) return false;
    _snap();
    final fromWaste = sc == 7;
    setState(() {
      tab[i].addAll(cs); up[i] += cs.length; _remove(cs.length);
      if (fromWaste) score += 5;
      moves++; hSrc = -1;
    });
    return true;
  }

  bool _toFound({bool snap = true}) {
    if (sc < 0) return false;
    final cs = _sel();
    if (cs.length != 1 || !_canFound(cs.first)) return false;
    if (snap) _snap();
    setState(() { found[cs.first.s].add(cs.first); _remove(1); score += 10; moves++; hSrc = -1; });
    _check();
    return true;
  }

  void _auto() {
    final before = hist.length;
    _snap();
    var moved = true, any = false;
    while (moved) {
      moved = false;
      for (var i = 0; i < 8 && !moved; i++) {
        if (i == 7 ? waste.isEmpty : tab[i].isEmpty) continue;
        sc = i; si = i == 7 ? 0 : tab[i].length - 1;
        if (_toFound(snap: false)) { moved = true; any = true; } else { sc = -1; }
      }
    }
    if (!any && hist.length > before) hist.removeLast();
    setState(() {});
  }

  void _check() {
    if (found.every((f) => f.length == 13) && !won) {
      won = true;
      Profile.addCoins(50);
      Profile.addXp(20);
      showWin(context, 'আপনি', kCol[1], _init, reward: 50);
    }
  }

  void _stock() {
    _snap();
    setState(() {
      sc = -1; hSrc = -1; moves++;
      if (stock.isNotEmpty) {
        waste.add(stock.removeLast());
      } else {
        stock = waste.reversed.toList();
        waste = [];
        score = score >= 20 ? score - 20 : 0;
      }
    });
  }

  void _tapTab(int i, int j) {
    if (sc == i && si == j) { _toFound(); return; }
    if (sc >= 0 && _toTab(i)) return;
    if (j >= tab[i].length - up[i]) setState(() { sc = i; si = j; });
  }

  // ── হিন্ট ──
  void _setHint(int src, int idx, int dst) {
    setState(() { hSrc = src; hIdx = idx; hDst = dst; sc = -1; });
    Future.delayed(const Duration(milliseconds: 2800), () { if (mounted) setState(() => hSrc = -1); });
  }

  void _hint() {
    if (won) return;
    for (var i = 0; i < 8; i++) {
      final c = i == 7 ? (waste.isEmpty ? null : waste.last) : (tab[i].isEmpty ? null : tab[i].last);
      if (c != null && _canFound(c)) { _setHint(i, i == 7 ? 0 : tab[i].length - 1, 10 + c.s); return; }
    }
    for (var i = 0; i < 7; i++) {
      for (var j = tab[i].length - up[i]; j < tab[i].length; j++) {
        if (j < 0) continue;
        for (var d = 0; d < 7; d++) {
          if (d == i || !_canTab(tab[i][j], d)) continue;
          if (tab[d].isEmpty && j == 0) continue;
          _setHint(i, j, d);
          return;
        }
      }
    }
    if (waste.isNotEmpty) {
      for (var d = 0; d < 7; d++) {
        if (_canTab(waste.last, d)) { _setHint(7, 0, d); return; }
      }
    }
    if (stock.isNotEmpty || waste.length > 1) { _setHint(8, 0, -1); return; }
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('আর কোনো চাল নেই — আনডু বা নতুন গেম চেষ্টা করুন')));
  }

  String _time() => '${bnNum(secs ~/ 60).padLeft(2, '০')}:${bnNum(secs % 60).padLeft(2, '০')}';

  Widget _stat(String l, String v) => Column(mainAxisSize: MainAxisSize.min, children: [
        Text(l, style: const TextStyle(fontSize: 12.5, color: Colors.white70, fontWeight: FontWeight.w700)),
        const SizedBox(height: 2),
        Text(v, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
      ]);

  Widget _slot(double w, {Widget? child, bool gold = false}) => Container(
        width: w,
        height: w * 1.4,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Colors.black.withOpacity(.18),
          borderRadius: BorderRadius.circular(w * .14),
          border: Border.all(color: gold ? AC.gold : Colors.white24, width: gold ? 3 : 1.5),
        ),
        child: child,
      );

  Widget _act(IconData ic, String t, VoidCallback? on, Color col) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: on == null ? null : () { tick(); on(); },
        child: Opacity(
          opacity: on == null ? .4 : 1,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(ic, size: 32, color: col),
            const SizedBox(height: 4),
            Text(t, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700)),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Container(
          decoration: const BoxDecoration(gradient: RadialGradient(center: Alignment(0, -.1), radius: 1.1, colors: [Color(0xFF348F59), Color(0xFF155A31), Color(0xFF0A3820)])),
          child: SafeArea(
            child: LayoutBuilder(builder: (_, bc) {
              final cw = (bc.maxWidth - 16) / 7, w = cw - 4;
              final dn = w * .2, upO = w * .46;
              double colH(int i) {
                final nd = tab[i].length - up[i];
                return (nd < 0 ? 0 : nd) * dn + (tab[i].length - (nd < 0 ? 0 : nd)) * upO + w * 1.4 + 20;
              }

              return Column(children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
                  child: Row(children: [
                    CircleBtn(Icons.arrow_back_rounded, () => Navigator.pop(context)),
                    Expanded(child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [_stat('স্কোর', bnNum(score)), _stat('সময়', _time()), _stat('চাল', bnNum(moves))])),
                    const SizedBox(width: 44),
                  ]),
                ),
                const SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Row(children: [
                    for (var s = 0; s < 4; s++)
                      SizedBox(
                        width: cw,
                        child: GestureDetector(
                          onTap: _toFound,
                          child: found[s].isEmpty
                              ? _slot(w, gold: hSrc >= 0 && hDst == 10 + s, child: SuitIcon(s, size: w * .5, color: AC.gold.withOpacity(.55)))
                              : cardW(found[s].last, w: w, hint: hSrc >= 0 && hDst == 10 + s),
                        ),
                      ),
                    SizedBox(width: cw),
                    SizedBox(
                      width: cw,
                      child: waste.isEmpty
                          ? _slot(w)
                          : cardW(waste.last, w: w, sel: sc == 7, hint: hSrc == 7, onTap: () {
                              if (sc == 7) { _toFound(); } else { setState(() { sc = 7; si = 0; }); }
                            }),
                    ),
                    SizedBox(
                      width: cw,
                      child: GestureDetector(
                        onTap: _stock,
                        child: stock.isEmpty
                            ? _slot(w, child: Icon(Icons.refresh_rounded, color: Colors.white54, size: w * .6))
                            : cardW(null, w: w, hint: hSrc == 8),
                      ),
                    ),
                  ]),
                ),
                const SizedBox(height: 14),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      for (var i = 0; i < 7; i++)
                        SizedBox(
                          width: cw,
                          height: colH(i),
                          child: GestureDetector(
                            onTap: () => _toTab(i),
                            behavior: HitTestBehavior.opaque,
                            child: Stack(children: [
                              if (tab[i].isEmpty) _slot(w, gold: hSrc >= 0 && hDst == i),
                              for (var j = 0; j < tab[i].length; j++)
                                Positioned(
                                  top: j < tab[i].length - up[i] ? j * dn : (tab[i].length - up[i]) * dn + (j - (tab[i].length - up[i])) * upO,
                                  child: cardW(j < tab[i].length - up[i] ? null : tab[i][j], w: w,
                                      sel: sc == i && j >= si,
                                      hint: hSrc >= 0 && hSrc < 7 && ((hSrc == i && j == hIdx) || (hDst == i && j == tab[i].length - 1)),
                                      onTap: j < tab[i].length - up[i] ? null : () => _tapTab(i, j)),
                                ),
                            ]),
                          ),
                        ),
                    ]),
                  ),
                ),
                Container(
                  margin: const EdgeInsets.fromLTRB(12, 6, 12, 10),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), color: Colors.black.withOpacity(.35)),
                  child: Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
                    _act(Icons.style_rounded, 'নতুন গেম', _init, const Color(0xFFB39DFF)),
                    _act(Icons.lightbulb_rounded, 'হিন্ট', _hint, AC.gold),
                    _act(Icons.auto_fix_high_rounded, 'অটো', _auto, AC.cyan),
                    _act(Icons.undo_rounded, 'আনডু', hist.isEmpty ? null : _undo, const Color(0xFFFF7A59)),
                  ]),
                ),
              ]);
            }),
          ),
        ),
      );
}
