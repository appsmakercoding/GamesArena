import 'dart:async';
import 'package:flutter/material.dart';
import 'common.dart';
import 'game_ui.dart';
import 'ui.dart';

class PashaPage extends StatefulWidget {
  final int n;
  final bool vsPc;
  const PashaPage(this.n, this.vsPc, {super.key});
  @override
  State<PashaPage> createState() => _PashaState();
}

class _PashaState extends State<PashaPage> {
  late List<int> sc;
  List<int> d = [0, 0, 0];
  List<bool> hold = [false, false, false];
  int turn = 0, round = 1, left = 3;
  bool rolling = false, over = false;
  bool get bot => widget.vsPc && turn > 0;
  List<bool> get bots => [for (var i = 0; i < widget.n; i++) widget.vsPc && i > 0];

  @override
  void initState() {
    super.initState();
    _init();
  }

  void _init() {
    sc = List.filled(widget.n, 0);
    turn = 0; round = 1; over = false; _reset();
    setState(() {});
  }

  void _reset() {
    d = [0, 0, 0]; hold = [false, false, false]; left = 3; rolling = false;
    if (bot) Future.delayed(const Duration(milliseconds: 900), () { if (mounted && !over) _roll(); });
  }

  int _score() {
    final s = [...d]..sort();
    var p = s[0] + s[1] + s[2];
    if (s[0] == s[2]) {
      p += 30;
    } else if (s[0] == s[1] || s[1] == s[2]) {
      p += 10;
    } else if (s[1] == s[0] + 1 && s[2] == s[1] + 1) {
      p += 20;
    }
    return p;
  }

  void _roll() {
    if (rolling || left == 0 || over) return;
    rolling = true;
    var k = 0;
    Timer.periodic(const Duration(milliseconds: 70), (t) {
      if (!mounted) { t.cancel(); return; }
      setState(() { for (var i = 0; i < 3; i++) { if (!hold[i]) d[i] = rnd.nextInt(6) + 1; } });
      if (++k >= 8) {
        t.cancel();
        setState(() { rolling = false; left--; });
        if (bot) {
          Future.delayed(const Duration(milliseconds: 900), _botStep);
        } else if (left == 0) {
          Future.delayed(const Duration(milliseconds: 700), _end);
        }
      }
    });
  }

  void _botStep() {
    if (!mounted || over) return;
    if (left == 0 || (d[0] == d[1] && d[1] == d[2])) { _end(); return; }
    setState(() {
      for (var i = 0; i < 3; i++) {
        final same = d.where((e) => e == d[i]).length > 1;
        hold[i] = same || (d.toSet().length == 3 && d[i] >= 5);
      }
    });
    _roll();
  }

  void _end() {
    if (!mounted || over || d[0] == 0) return;
    setState(() { sc[turn] += _score(); turn++; });
    if (turn == widget.n) {
      turn = 0; round++;
      if (round > 5) {
        over = true;
        final w = sc.indexOf(sc.reduce((a, b) => a > b ? a : b));
        setState(() {});
        final rw = giveWinReward(vsPc: widget.vsPc, turn: w, net: null);
        showWin(context, '${kNames[w]} (${sc[w]} পয়েন্ট)', kCol[w], _init, reward: rw);
        return;
      }
    }
    setState(_reset);
  }

  @override
  Widget build(BuildContext context) {
    final rows = widget.n > 2 ? 2 : 1;
    return GameScaffold(
      title: 'পাশা • রাউন্ড ${bnNum(round > 5 ? 5 : round)}/৫',
      onRestart: _init,
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
          child: PlayerStrip([
            for (var i = 0; i < widget.n; i++)
              PlayerChip(
                name: playerName(i, n: widget.n, bots: bots, vsPc: widget.vsPc),
                sub: 'স্কোর ${bnNum(sc[i])}',
                color: kCol[i],
                active: i == turn && !over,
              ),
          ]),
        ),
        SizedBox(height: rows == 1 ? 10 : 2),
        const Spacer(),
        Container(
          margin: const EdgeInsets.symmetric(horizontal: 16),
          padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(28),
            gradient: const LinearGradient(colors: [Color(0xFF2A1B6B), Color(0xFF150C3A)], begin: Alignment.topCenter, end: Alignment.bottomCenter),
            border: Border.all(color: AC.gold.withOpacity(.4), width: 1.5),
            boxShadow: [BoxShadow(color: AC.violet.withOpacity(.4), blurRadius: 24)],
          ),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (var i = 0; i < 3; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Column(children: [
                    DiceView(d[i], size: 82, active: hold[i], rolling: rolling && !hold[i], color: hold[i] ? AC.green : kCol[turn],
                        onTap: bot || left == 3 || left == 0 || rolling ? null : () => setState(() => hold[i] = !hold[i])),
                    const SizedBox(height: 8),
                    Text(hold[i] ? '🔒 রাখা' : ' ', style: const TextStyle(color: AC.green, fontWeight: FontWeight.w800)),
                  ]),
                ),
            ]),
            const SizedBox(height: 8),
            Text(d[0] == 0 ? 'ডাইস ছুড়ুন' : 'এই চালের স্কোর: ${bnNum(_score())}', style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: AC.gold)),
          ]),
        ),
        const Spacer(),
        if (!bot)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(children: [
              Expanded(
                flex: 3,
                child: GlossBtn(left == 3 ? 'ছুড়ুন' : 'আবার ছুড়ুন (${bnNum(left)})', icon: Icons.casino_rounded, colors: [lighten(kCol[turn], .2), darken(kCol[turn], .1)], onTap: rolling || left == 0 ? null : _roll),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: GlossBtn('রাখুন', icon: Icons.check_rounded, colors: AC.greenGrad, onTap: rolling || left == 3 ? null : _end),
              ),
            ]),
          ),
        const Padding(
          padding: EdgeInsets.all(14),
          child: Text('৩ ডাইস • জোড়া +১০, সিকোয়েন্স +২০, তিনটি সমান +৩০। ডাইসে ট্যাপ করে রেখে আবার ছুড়ুন।',
              textAlign: TextAlign.center, style: TextStyle(color: Colors.white54, fontSize: 12)),
        ),
      ]),
    );
  }
}
