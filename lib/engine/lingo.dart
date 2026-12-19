import 'dart:convert';
import 'dart:typed_data';

import '../minted/ph.dart';
import '../minted/prop.dart';
import 'croupier.dart';

abstract final class Lingo {
  static final Map<int, String> _lines = <int, String>{};
  static final Map<int, String> _names = <int, String>{};
  static final String empty = String.fromCharCodes(const <int>[]);

  static String unmask(int row) {
    final String? cached = _names[row];
    if (cached != null) return cached;
    if (row < 0 || row >= Prop.masked.length) return empty;
    int k = (row * 0x6B + 0xA7) & 0xFF;
    final List<int> src = Prop.masked[row];
    final Uint8List plain = Uint8List(src.length);
    for (int i = 0; i < src.length; i++) {
      final int c = src[i] & 0xFF;
      final int p = (c - k) & 0xFF;
      k = (((k << 3) | (k >>> 5)) & 0xFF) ^ c ^ 0x5D;
      plain[i] = p;
    }
    final String out = utf8.decode(plain, allowMalformed: true);
    _names[row] = out;
    return out;
  }

  static String line(int id) {
    final String? cached = _lines[id];
    if (cached != null) return cached;
    if (!Croupier.shared.running) return empty;
    final Receipt reply = Croupier.shared.send(Call.text, Chit.word(id));
    final Uint8List raw = reply.blob();
    if (raw.isEmpty) return empty;
    final String text = utf8.decode(raw, allowMalformed: true);
    if (text.isNotEmpty) {
      _lines[id] = text;
    }
    return text;
  }

  static String put(int id, List<String> values) {
    String text = line(id);
    for (int i = 0; i < values.length; i++) {
      final String mark = String.fromCharCode(0x11 + i);
      text = text.replaceAll(mark, values[i]);
    }
    return text;
  }

  static void preload() {
    if (!Croupier.shared.running) return;
    final Receipt reply = Croupier.shared.send(Call.textCount);
    final int total = reply.u32();
    for (int id = 0; id < total; id++) {
      line(id);
    }
  }

  static String numStr(int value) => value.toString();

  static String money(int amount) {
    final String raw = amount.toString();
    final String sep = line(Ph.fmtGroup);
    if (raw.length <= 3 || sep.isEmpty) return raw;
    final List<int> codes = <int>[];
    final List<int> sepCodes = sep.codeUnits;
    for (int i = 0; i < raw.length; i++) {
      if (i > 0 && (raw.length - i) % 3 == 0) {
        codes.addAll(sepCodes);
      }
      codes.add(raw.codeUnitAt(i));
    }
    return String.fromCharCodes(codes);
  }

  static String compact(int amount) {
    if (amount >= 1000000000) {
      return _scaled(amount, 1000000000, Ph.fmtB);
    }
    if (amount >= 1000000) {
      return _scaled(amount, 1000000, Ph.fmtM);
    }
    if (amount >= 10000) {
      return _scaled(amount, 1000, Ph.fmtK);
    }
    return money(amount);
  }

  static String _scaled(int amount, int unit, int phId) {
    final int tenths = (amount * 10 + unit ~/ 2) ~/ unit;
    String figure = (tenths ~/ 10).toString();
    if (tenths % 10 != 0 && tenths < 1000) {
      figure = figure + line(Ph.fmtDot) + (tenths % 10).toString();
    }
    return put(phId, <String>[figure]);
  }

  static String _pad2(int n) {
    if (n < 10) {
      return String.fromCharCodes(<int>[0x30, 0x30 + n.clamp(0, 9)]);
    }
    return n.toString();
  }

  static String timer(int seconds) {
    final int s = seconds < 0 ? 0 : seconds;
    if (s >= 3600) {
      return put(Ph.fmtHms, <String>[
        (s ~/ 3600).toString(),
        _pad2((s ~/ 60) % 60),
        _pad2(s % 60),
      ]);
    }
    return put(Ph.fmtMs, <String>[
      _pad2(s ~/ 60),
      _pad2(s % 60),
    ]);
  }

  static String mult(int value) => put(Ph.fmtX, <String>[value.toString()]);
}
