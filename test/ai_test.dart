import 'package:flutter_test/flutter_test.dart';
import 'package:medfolio/ai.dart';

void main() {
  test('dropped connections are recognised for retry', () {
    expect(AiClient.isDroppedConnection(Exception('ClientException: Software caused connection abort, uri=https://x')), isTrue);
    expect(AiClient.isDroppedConnection(Exception('SocketException: Connection reset by peer')), isTrue);
    expect(AiClient.isDroppedConnection(Exception('FormatException: bad json')), isFalse);
  });
}
