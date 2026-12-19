import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';

import '../engine/croupier.dart';
import '../engine/lingo.dart';
import '../minted/prop.dart';

final class AudioService {
  AudioService._();
  static final AudioService shared = AudioService._();

  final AudioPlayer _musicPlayer = AudioPlayer();
  final List<AudioPlayer> _sfxPool = List<AudioPlayer>.generate(
    4,
    (_) => AudioPlayer(),
  );
  int _sfxCursor = 0;

  bool _soundOn = true;
  bool _musicOn = true;
  bool _hapticsOn = true;
  bool _musicPlaying = false;
  bool _ready = false;

  bool get soundOn => _soundOn;
  bool get musicOn => _musicOn;
  bool get hapticsOn => _hapticsOn;

  Future<void> prepare() async {
    if (_ready) return;
    _ready = true;
    try {
      await _musicPlayer.setReleaseMode(ReleaseMode.loop);
      await _musicPlayer.setVolume(0.32);
    } catch (_) {}
  }

  void follow(int switches) {
    final bool nextSound = (switches & Pref.sound) != 0;
    final bool nextMusic = (switches & Pref.music) != 0;
    final bool nextHaptics = (switches & Pref.haptics) != 0;
    _soundOn = nextSound;
    _hapticsOn = nextHaptics;
    if (_musicOn != nextMusic) {
      _musicOn = nextMusic;
      if (_musicOn) {
        resumeMusic();
      } else {
        pauseMusic();
      }
    } else if (_musicOn && !_musicPlaying) {
      resumeMusic();
    }
  }

  Future<void> resumeMusic() async {
    if (!_musicOn || !_ready) return;
    try {
      await _musicPlayer.play(AssetSource(Lingo.unmask(Prop.sndMusic)));
      _musicPlaying = true;
    } catch (_) {}
  }

  Future<void> pauseMusic() async {
    try {
      await _musicPlayer.pause();
      _musicPlaying = false;
    } catch (_) {}
  }

  Future<void> _playSfx(int propId, {double volume = 0.7}) async {
    if (!_soundOn || !_ready) return;
    final AudioPlayer p = _sfxPool[_sfxCursor];
    _sfxCursor = (_sfxCursor + 1) % _sfxPool.length;
    try {
      await p.setVolume(volume);
      await p.play(AssetSource(Lingo.unmask(propId)));
    } catch (_) {}
  }

  void click() {
    if (_hapticsOn) {
      HapticFeedback.selectionClick();
    }
    _playSfx(Prop.sndClick, volume: 0.55);
  }

  void dropBall() {
    if (_hapticsOn) {
      HapticFeedback.lightImpact();
    }
    _playSfx(Prop.sndDrop, volume: 0.65);
  }

  void pegHit() {
    _playSfx(Prop.sndPeg, volume: 0.35);
  }

  void win() {
    if (_hapticsOn) {
      HapticFeedback.mediumImpact();
    }
    _playSfx(Prop.sndWin, volume: 0.75);
  }

  void bigWin() {
    if (_hapticsOn) {
      HapticFeedback.heavyImpact();
    }
    _playSfx(Prop.sndBig, volume: 0.90);
  }

  void coin() {
    if (_hapticsOn) {
      HapticFeedback.lightImpact();
    }
    _playSfx(Prop.sndCoin, volume: 0.70);
  }

  void bonus() {
    if (_hapticsOn) {
      HapticFeedback.heavyImpact();
    }
    _playSfx(Prop.sndBonus, volume: 0.85);
  }
}
