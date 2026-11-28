import 'package:audioplayers/audioplayers.dart';
import 'profile.dart';

/// সাউন্ড ইফেক্ট (assets/sounds/*.wav) — সেটিংস থেকে বন্ধ করা যায়
class Sfx {
  static final Map<String, AudioPlayer> _p = {};

  static AudioPlayer _player(String n) => _p.putIfAbsent(n, () {
        final pl = AudioPlayer();
        pl.setPlayerMode(PlayerMode.lowLatency);
        return pl;
      });

  static void play(String n, {double vol = 1.0}) {
    if (!Profile.sound) return;
    () async {
      try {
        final pl = _player(n);
        await pl.stop();
        await pl.play(AssetSource('sounds/$n.wav'), volume: vol);
      } catch (_) {}
    }();
  }
}
