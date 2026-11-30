import 'dart:math' as math;
import 'dart:typed_data';
import 'package:audioplayers/audioplayers.dart';

/// কোনো mp3/wav ফাইল ছাড়াই কোড থেকে আওয়াজ বানায়, তাই asset-এর ঝামেলা নেই।
/// pubspec.yaml-এ লাগবে:  audioplayers: ^6.0.0
/// ব্যবহার:  Sfx.play('roll' | 'step' | 'six' | 'capture' | 'home' | 'win');
class Sfx {
  static bool enabled = true;
  static final _pool = List.generate(4, (_) => AudioPlayer());
  static int _i = 0;
  static final Map<String, Uint8List> _cache = {};

  // [কম্পাঙ্ক Hz, সময় ms, শুরুর সময় ms]
  static const _defs = <String, List<List<double>>>{
    'roll': [[300, 45, 0], [420, 45, 70], [260, 45, 140], [480, 45, 210], [340, 45, 280], [440, 45, 350]],
    'step': [[520, 60, 0]],
    'tap': [[700, 40, 0]],
    'six': [[660, 110, 0], [880, 110, 100], [1100, 160, 200]],
    'capture': [[400, 130, 0], [300, 130, 100], [200, 200, 200]],
    'home': [[523, 130, 0], [659, 130, 90], [784, 130, 180], [1046, 220, 270]],
    'win': [[523, 180, 0], [659, 180, 130], [784, 180, 260], [1046, 180, 390], [1318, 350, 520]],
  };

  static Uint8List _build(List<List<double>> notes) {
    const rate = 22050;
    final total = notes.map((n) => n[2] + n[1]).reduce(math.max);
    final len = (rate * total / 1000).ceil();
    final pcm = Int16List(len);
    for (final n in notes) {
      final st = (rate * n[2] / 1000).floor(), cnt = (rate * n[1] / 1000).floor();
      for (var k = 0; k < cnt && st + k < len; k++) {
        final env = math.exp(-4.0 * k / cnt);
        final v = math.sin(2 * math.pi * n[0] * k / rate) * env * 14000;
        pcm[st + k] = (pcm[st + k] + v).clamp(-32000, 32000).toInt();
      }
    }
    final b = ByteData(44 + len * 2);
    void s(int o, String t) {
      for (var i = 0; i < t.length; i++) {
        b.setUint8(o + i, t.codeUnitAt(i));
      }
    }
    s(0, 'RIFF');
    b.setUint32(4, 36 + len * 2, Endian.little);
    s(8, 'WAVEfmt ');
    b.setUint32(16, 16, Endian.little);
    b.setUint16(20, 1, Endian.little);
    b.setUint16(22, 1, Endian.little);
    b.setUint32(24, rate, Endian.little);
    b.setUint32(28, rate * 2, Endian.little);
    b.setUint16(32, 2, Endian.little);
    b.setUint16(34, 16, Endian.little);
    s(36, 'data');
    b.setUint32(40, len * 2, Endian.little);
    for (var i = 0; i < len; i++) {
      b.setInt16(44 + i * 2, pcm[i], Endian.little);
    }
    return b.buffer.asUint8List();
  }

  static Future<void> play(String name, {double vol = 1.0}) async {
    if (!enabled) return;
    final def = _defs[name];
    if (def == null) return;
    try {
      final bytes = _cache.putIfAbsent(name, () => _build(def));
      final p = _pool[_i++ % _pool.length];
      await p.stop();
      await p.play(BytesSource(bytes), volume: vol.clamp(0.0, 1.0).toDouble());
    } catch (_) {}
  }
}
