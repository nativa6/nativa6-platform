import 'package:flutter_test/flutter_test.dart';
import 'package:nativa6_mobile/messages_service.dart';

void main() {
  test('message filters expose the four requested categories', () {
    expect(MessageFilter.values, [
      MessageFilter.all,
      MessageFilter.online,
      MessageFilter.frequent,
      MessageFilter.unanswered,
    ]);
  });
}
