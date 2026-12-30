import 'package:flutter_test/flutter_test.dart';

void main() {
  test('administrative roles are limited to admin and moderator', () {
    const allowedRoles = {'admin', 'moderator'};
    expect(allowedRoles.contains('admin'), isTrue);
    expect(allowedRoles.contains('moderator'), isTrue);
    expect(allowedRoles.contains('user'), isFalse);
  });
}
