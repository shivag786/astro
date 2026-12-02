import 'package:dharm_core/dharm_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('money format uses Indian grouping', () {
    expect(formatMoney(1001), '₹1,001');
    expect(formatMoney(150000), '₹1,50,000');
  });
}
