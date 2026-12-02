import 'package:astro_app/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('parses astrologer json', () {
    final a = Astrologer.fromJson({
      'id': 1,
      'name': 'Pandit Ravi',
      'languages': ['Hindi'],
      'skills': ['Vedic'],
      'rating': 4.5,
      'online': true,
    });
    expect(a.name, 'Pandit Ravi');
    expect(a.online, isTrue);
    expect(a.skills.first, 'Vedic');
  });

  test('formats durations', () {
    expect(formatDuration(45), '45 sec');
    expect(formatDuration(125), '2 min 5 sec');
  });
}
