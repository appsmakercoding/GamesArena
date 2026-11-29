import 'dart:math' as math;
import 'dart:typed_data';
import 'package:audioplayers/audioplayers.dart';
import 'profile.dart';

/// সাউন্ড ইফেক্ট — কোনো অডিও ফাইল লাগে না, কোডেই তৈরি হয় (ছোট WAV)।
/// সেটিংস থেকে বন্ধ করা যায়।
class Sfx {
  static const int _sr = 22050;
  static final Map<String, Uint8List> _bytes = {};
  static final Map<String, AudioPlayer> _p = {};

  static void play(String n, {double vol = 1.0}) {
    if (!Profile.sound) return;
    () async {
      try {
        final data = _bytes.putIfAbsent(n, () => _make(n));
        final pl = _p.putIfAbsent(n, () => AudioPlayer());
        await pl.stop();
        await pl.play(BytesSource(data), volume: vol);
      } catch (_) {}
    }();
  }

  // ── সংশ্লেষণ ──
  static List<double> _bell(double f, double d, double dec) {
    final n = (_sr * d).toInt();
    return List.generate(n, (i) {
      final x = i / _sr;
      final v = math.sin(2 * math.pi * f * x) + .4 * math.sin(2 * math.pi * 2 * f * x) + .2 * math.sin(2 * math.pi * 3.01 * f * x);
      return v * math.exp(-dec * x) * math.min(1.0, x / .003);
    });
  }

  static void _mix(List<double> out, List<double> src, double at, [double gain = 1]) {
    final s = (at * _sr).toInt();
    for (var i = 0; i < src.length && s + i < out.length; i++) {
      out[s + i] += src[i] * gain;
    }
  }

  static Uint8List _make(String n) {
    final r = math.Random(7);
    double noise() => r.nextDouble() * 2 - 1;
    var out = <double>[];
    switch (n) {
      case 'roll':
        out = List.filled((_sr * .62).toInt(), 0.0);
        var tt = 0.0;
        for (var i = 0; i < 11; i++) {
          final f = 1800 + r.nextDouble() * 1800;
          final len = (.018 * _sr).toInt();
          final click = List.generate(len, (j) {
            final x = j / _sr;
            return (noise() * .5 + math.sin(2 * math.pi * f * x)) * math.exp(-260 * x);
          });
          _mix(out, click, tt, (1 - i * .05) * (.6 + .4 * r.nextDouble()));
          tt += .035 + (.075 - .035) * i / 10;
        }
        break;
      case 'step':
        out = List.generate((.10 * _sr).toInt(), (i) {
          final x = i / _sr;
          return math.sin(2 * math.pi * (480 + 220 * math.exp(-60 * x)) * x) * math.exp(-45 * x) + .25 * noise() * math.exp(-220 * x);
        });
        break;
      case 'capture':
        out = List.generate((.40 * _sr).toInt(), (i) {
          final x = i / _sr;
          return math.sin(2 * math.pi * (180 + 900 * math.exp(-9 * x)) * x) * math.exp(-8 * x) + .35 * noise() * math.exp(-40 * x);
        });
        break;
      case 'home':
        out = List.filled((.6 * _sr).toInt(), 0.0);
        _mix(out, _bell(660, .35, 8), 0);
        _mix(out, _bell(990, .45, 6), .12);
        break;
      case 'six':
        out = List.filled((.55 * _sr).toInt(), 0.0);
        const fs = [523.25, 659.25, 783.99];
        for (var k = 0; k < 3; k++) {
          _mix(out, _bell(fs[k], .3, 9), k * .09);
        }
        break;
      case 'win':
        out = List.filled((1.6 * _sr).toInt(), 0.0);
        const ws = [523.25, 659.25, 783.99, 1046.5];
        for (var k = 0; k < 4; k++) {
          _mix(out, _bell(ws[k], .7, 4), k * .16);
        }
        for (final f in ws) {
          _mix(out, _bell(f, .85, 3.2), .7, .6);
        }
        break;
      default: // tap
        out = List.generate((.05 * _sr).toInt(), (i) {
          final x = i / _sr;
          return math.sin(2 * math.pi * 1100 * x) * math.exp(-110 * x);
        });
    }
    return _wav(out, n == 'tap' ? .55 : .85);
  }

  static Uint8List _wav(List<double> x, double peak) {
    var m = 1e-9;
    for (final v in x) {
      if (v.abs() > m) m = v.abs();
    }
    final n = x.length, f = math.min(100, n ~/ 4);
    final bd = ByteData(44 + n * 2);
    void str(int o, String s) {
      for (var i = 0; i < s.length; i++) {
        bd.setUint8(o + i, s.codeUnitAt(i));
      }
    }

    str(0, 'RIFF');
    bd.setUint32(4, 36 + n * 2, Endian.little);
    str(8, 'WAVE');
    str(12, 'fmt ');
    bd.setUint32(16, 16, Endian.little);
    bd.setUint16(20, 1, Endian.little);
    bd.setUint16(22, 1, Endian.little);
    bd.setUint32(24, _sr, Endian.little);
    bd.setUint32(28, _sr * 2, Endian.little);
    bd.setUint16(32, 2, Endian.little);
    bd.setUint16(34, 16, Endian.little);
    str(36, 'data');
    bd.setUint32(40, n * 2, Endian.little);
    for (var i = 0; i < n; i++) {
      var v = x[i] / m * peak;
      if (i < f) v *= i / f;
      if (i > n - f) v *= (n - i) / f;
      bd.setInt16(44 + i * 2, (v * 32767).round().clamp(-32768, 32767).toInt(), Endian.little);
    }
    return bd.buffer.asUint8List();
  }
}
