import 'package:dharm_core/dharm_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('parses live comments', () {
    final c = LiveComment.fromJson({'id': 3, 'name': 'Neha', 'body': 'Jai Shri Ram', 'kind': 'donation', 'amount': 101});
    expect(c.kind, 'donation');
    expect(c.amount, 101);
  });
}
