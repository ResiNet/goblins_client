import 'package:flutter_test/flutter_test.dart';
import 'package:goblins_client/qr/join_qr.dart';

void main() {
  test('extrae el código de distintos formatos de QR', () {
    expect(extractRoomCode('https://goblinsgambit.io/join/TURN-POET'), 'TURN-POET');
    expect(extractRoomCode('https://goblinsgambit.io/?code=turn-poet'), 'TURN-POET');
    expect(extractRoomCode('https://goblinsgambit.io/?room=TURN-POET&x=1'), 'TURN-POET');
    expect(extractRoomCode('https://goblinsgambit.io/#/lobby/TURN-POET'), 'TURN-POET');
    expect(extractRoomCode('TURN-POET'), 'TURN-POET');
    expect(extractRoomCode('turnpoet'), 'TURN-POET');
    expect(extractRoomCode('hola'), isNull);
    expect(extractRoomCode(''), isNull);
  });
}
