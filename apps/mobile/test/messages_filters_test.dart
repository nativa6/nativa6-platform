import 'package:flutter_test/flutter_test.dart';
import 'package:nativa6_mobile/messages_service.dart';

void main() {
  test('message filters expose the supported categories', () {
    expect(
      MessageFilter.values.map((filter) => filter.value).toList(),
      [
        'all',
        'unread',
        'unanswered',
        'groups',
        'direct',
      ],
    );
  });

  test('message filters have readable labels', () {
    expect(
      MessageFilter.values.map((filter) => filter.label).toList(),
      [
        'Todas',
        'Não lidas',
        'Não respondidas',
        'Grupos',
        'Diretas',
      ],
    );
  });
}
