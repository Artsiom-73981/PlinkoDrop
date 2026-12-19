import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:shared_preferences/shared_preferences.dart';

import '../minted/prop.dart';
import 'lingo.dart';

final class Chit {
  Chit([List<int>? initial]) : _bytes = initial != null ? List<int>.of(initial) : <int>[];

  final List<int> _bytes;
  List<int> get bytes => _bytes;

  void u8(int v) => _bytes.add(v & 0xFF);
  void bit(bool on) => _bytes.add(on ? 0xB1 : 0x4E);

  void u16(int v) {
    _bytes.add((v >>> 8) & 0xFF);
    _bytes.add(v & 0xFF);
  }

  void u32(int v) {
    _bytes.add((v >>> 24) & 0xFF);
    _bytes.add((v >>> 16) & 0xFF);
    _bytes.add((v >>> 8) & 0xFF);
    _bytes.add(v & 0xFF);
  }

  void i32(int v) => u32(v);

  void i64(int v) {
    for (int shift = 56; shift >= 0; shift -= 8) {
      _bytes.add((v >>> shift) & 0xFF);
    }
  }

  static Chit one(int value) => Chit(<int>[value & 0xFF]);

  static Chit word(int value) {
    final Chit c = Chit();
    c.u16(value);
    return c;
  }
}

final class Receipt {
  Receipt(this._data, {int from = 0}) : _at = from;

  final Uint8List _data;
  int _at;

  int u8() {
    if (_at >= _data.length) return 0;
    return _data[_at++];
  }

  int i8() {
    final int b = u8();
    return b >= 128 ? b - 256 : b;
  }

  bool bit() => (u8() & 0x80) != 0;

  int u16() {
    if (_at + 2 > _data.length) {
      _at = _data.length;
      return 0;
    }
    final int v = (_data[_at] << 8) | _data[_at + 1];
    _at += 2;
    return v;
  }

  int u32() {
    if (_at + 4 > _data.length) {
      _at = _data.length;
      return 0;
    }
    int v = 0;
    for (int i = 0; i < 4; i++) {
      v = ((v << 8) | _data[_at + i]) & 0xFFFFFFFF;
    }
    _at += 4;
    return v;
  }

  int u64() {
    if (_at + 8 > _data.length) {
      _at = _data.length;
      return 0;
    }
    int v = 0;
    for (int i = 0; i < 8; i++) {
      v = (v << 8) | _data[_at + i];
    }
    _at += 8;
    return v;
  }

  int len16() => u16();

  Uint8List blob() => chunk(len16());

  Uint8List chunk(int size) {
    final int count = size < 0 ? 0 : size;
    final int start = _at.clamp(0, _data.length);
    final int end = (_at + count).clamp(0, _data.length);
    _at = end;
    return _data.sublist(start, end);
  }
}

abstract final class Call {
  static const int hello = 0x68E4;
  static const int hub = 0x2BA9;
  static const int setBet = 0xB222;
  static const int setRisk = 0x3C14;
  static const int setBalls = 0x4D28;
  static const int selectArena = 0x5E39;
  static const int drop = 0x719F;
  static const int forceWin = 0x71A0;
  static const int equipBall = 0x9A11;
  static const int buyBall = 0x9A12;
  static const int upgradeLab = 0x9A13;
  static const int gamble = 0x7EB0;
  static const int gambleEnd = 0x8225;
  static const int pickView = 0x63BC;
  static const int pickChoose = 0x5CE1;
  static const int vaultOpen = 0x4F3A;
  static const int wheelView = 0x3617;
  static const int wheelSpin = 0x5408;
  static const int dailyView = 0x03B3;
  static const int dailyClaim = 0x8B94;
  static const int hourlyClaim = 0x7F19;
  static const int missions = 0x9152;
  static const int missionClaim = 0x638F;
  static const int achievements = 0x5660;
  static const int achClaim = 0x4E95;
  static const int stats = 0x1E3E;
  static const int toggle = 0xA1AB;
  static const int wipe = 0xE06C;
  static const int save = 0x9251;
  static const int text = 0x886A;
  static const int textCount = 0x0A07;
  static const int refill = 0x85B8;
  static const int arenaInfo = 0x964D;
}

abstract final class Pref {
  static const int haptics = 1 << 0;
  static const int tutorDone = 1 << 1;
  static const int sound = 1 << 2;
  static const int noticeAsked = 1 << 3;
  static const int turbo = 1 << 4;
  static const int music = 1 << 5;
  static const int noticeOn = 1 << 6;
  static const int adult = 1 << 7;
}

typedef _PxRiseNative = Pointer<Void> Function(
  Pointer<Uint8> save,
  Size saveLen,
  Uint64 seed,
  Pointer<Uint64> keyOut,
);
typedef _PxRiseDart = Pointer<Void> Function(
  Pointer<Uint8> save,
  int saveLen,
  int seed,
  Pointer<Uint64> keyOut,
);

typedef _PxDealNative = Pointer<Uint8> Function(
  Pointer<Void> table,
  Uint32 code,
  Pointer<Uint8> data,
  Size dataLen,
  Pointer<Size> replyLen,
);
typedef _PxDealDart = Pointer<Uint8> Function(
  Pointer<Void> table,
  int code,
  Pointer<Uint8> data,
  int dataLen,
  Pointer<Size> replyLen,
);

typedef _PxAllocNative = Pointer<Uint8> Function(Size len);
typedef _PxAllocDart = Pointer<Uint8> Function(int len);

typedef _PxShedNative = Void Function(Pointer<Uint8> reply, Size len);
typedef _PxShedDart = void Function(Pointer<Uint8> reply, int len);

typedef _PxRestNative = Void Function(Pointer<Void> table);
typedef _PxRestDart = void Function(Pointer<Void> table);

final class Croupier {
  Croupier._();
  static final Croupier shared = Croupier._();

  Pointer<Void>? _table;
  int _sessionKey = 0;
  int _upCount = 0;
  int _downCount = 0;
  bool _unsaved = false;
  SharedPreferences? _prefs;

  late final _PxRiseDart _pxRise;
  late final _PxDealDart _pxDeal;
  late final _PxAllocDart _pxAlloc;
  late final _PxShedDart _pxShed;
  late final _PxRestDart _pxRest;
  bool _bound = false;

  static const int _golden = 0xD1B54A32D192ED03;
  static const int _step = 0xA0761D6478BD642F;
  static const int _dirUp = 0x13C6A5F02B9D4E87;
  static const int _dirDown = 0x6E01D97BC4823FA5;

  bool get running => _table != null && _table != nullptr;

  DynamicLibrary _openLib() {
    if (Platform.isAndroid) {
      return DynamicLibrary.open(Lingo.unmask(Prop.libAndroid));
    }
    try {
      return DynamicLibrary.open(Lingo.unmask(Prop.libMacos));
    } catch (_) {
      return DynamicLibrary.open(Lingo.unmask(Prop.libMacosAlt));
    }
  }

  void _bind() {
    if (_bound) return;
    final DynamicLibrary lib = _openLib();
    _pxRise = lib.lookupFunction<_PxRiseNative, _PxRiseDart>(
      Lingo.unmask(Prop.symRise),
    );
    _pxDeal = lib.lookupFunction<_PxDealNative, _PxDealDart>(
      Lingo.unmask(Prop.symDeal),
    );
    _pxAlloc = lib.lookupFunction<_PxAllocNative, _PxAllocDart>(
      Lingo.unmask(Prop.symAlloc),
    );
    _pxShed = lib.lookupFunction<_PxShedNative, _PxShedDart>(
      Lingo.unmask(Prop.symShed),
    );
    _pxRest = lib.lookupFunction<_PxRestNative, _PxRestDart>(
      Lingo.unmask(Prop.symRest),
    );
    _bound = true;
  }

  Future<void> boot() async {
    if (running) return;
    _bind();
    _prefs = await SharedPreferences.getInstance();
    final String? b64 = _prefs?.getString(Lingo.unmask(Prop.fileSave));
    final Uint8List saveBytes = (b64 != null && b64.isNotEmpty)
        ? base64Decode(b64)
        : Uint8List(0);

    final Random rng = Random.secure();
    final int seed = (rng.nextInt(1 << 32) << 32) ^
        rng.nextInt(1 << 32) ^
        DateTime.now().microsecondsSinceEpoch;

    final Pointer<Uint8> savePtr = _pxAlloc(saveBytes.length.clamp(1, 1 << 20));
    if (saveBytes.isNotEmpty) {
      savePtr.asTypedList(saveBytes.length).setAll(0, saveBytes);
    }
    final Pointer<Uint64> keyPtr = _pxAlloc(8).cast<Uint64>();
    keyPtr.value = 0;

    _table = _pxRise(
      saveBytes.isEmpty ? nullptr : savePtr,
      saveBytes.length,
      seed,
      keyPtr,
    );
    _sessionKey = keyPtr.value;

    _pxShed(savePtr, saveBytes.length.clamp(1, 1 << 20));
    _pxShed(keyPtr.cast<Uint8>(), 8);
  }

  Receipt send(int code, [Chit? args]) {
    final Pointer<Void>? table = _table;
    if (table == null || table == nullptr) return Receipt(Uint8List(0));

    final DateTime now = DateTime.now();
    final Chit req = Chit();
    req.i32(now.timeZoneOffset.inSeconds);
    req.i64(now.millisecondsSinceEpoch ~/ 1000);
    if (args != null) {
      req.bytes.addAll(args.bytes);
    }

    final Uint8List payload = Uint8List.fromList(req.bytes);
    _stir(payload, _sessionKey, _upCount, _dirUp);
    _upCount = _upCount + 1;

    final int inLen = payload.length.clamp(1, 1 << 20);
    final Pointer<Uint8> inPtr = _pxAlloc(inLen);
    if (payload.isNotEmpty) {
      inPtr.asTypedList(payload.length).setAll(0, payload);
    }
    final Pointer<Size> lenPtr = _pxAlloc(8).cast<Size>();
    lenPtr.value = 0;

    final Pointer<Uint8> raw = _pxDeal(
      table,
      code,
      inPtr,
      payload.length,
      lenPtr,
    );
    final int outLen = lenPtr.value;
    _pxShed(inPtr, inLen);
    _pxShed(lenPtr.cast<Uint8>(), 8);

    if (raw == nullptr || outLen <= 0) {
      return Receipt(Uint8List(0));
    }

    final Uint8List reply = Uint8List.fromList(raw.asTypedList(outLen));
    _pxShed(raw, outLen);

    _stir(reply, _sessionKey, _downCount, _dirDown);
    _downCount = _downCount + 1;

    if (reply.length > 2 && (reply[2] & 1) == 1) {
      _unsaved = true;
    }
    return Receipt(reply, from: 3);
  }

  Future<void> persist({bool force = false}) async {
    if (!running || (!_unsaved && !force)) return;
    final Receipt reply = send(Call.save);
    final Uint8List blob = reply.blob();
    if (blob.isEmpty) return;
    final String encoded = base64Encode(blob);
    await _prefs?.setString(Lingo.unmask(Prop.fileSave), encoded);
    _unsaved = false;
  }

  void dispose() {
    final Pointer<Void>? table = _table;
    if (table != null && table != nullptr) {
      _pxRest(table);
      _table = null;
    }
  }

  static int _mix(int input) {
    int z = input;
    z ^= z >>> 27;
    z = z * 0x3C79AC492BA7B653;
    z ^= z >>> 33;
    z = z * 0x1C69B3F74AC4AE35;
    return z ^ (z >>> 27);
  }

  static void _stir(Uint8List bytes, int key, int seq, int dir) {
    final int rotated = (key << 13) | (key >>> 51);
    final int base = rotated ^ (seq * _step) ^ dir;
    int word = 0;
    for (int i = 0; i < bytes.length; i++) {
      if ((i & 7) == 0) {
        word = _mix(base + ((i ~/ 8 + 1) * _golden));
      }
      final int shift = (i & 7) * 8;
      bytes[i] = (bytes[i] ^ ((word >>> shift) & 0xFF)) & 0xFF;
    }
  }
}
