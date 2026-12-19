import 'package:flutter_test/flutter_test.dart';
import 'package:plinkodropgame/engine/lingo.dart';
import 'package:plinkodropgame/minted/prop.dart';

void main() {
  test(Lingo.unmask(Prop.txtLoading), () {
    expect(Lingo.unmask(Prop.txtLoading).isNotEmpty, isTrue);
  });
}
