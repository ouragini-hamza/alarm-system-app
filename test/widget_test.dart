import 'package:flutter_test/flutter_test.dart';

void main() {
  test('recharge code format accepts 8 to 20 digits only', () {
    final pattern = RegExp(r'^\d{8,20};
    expect(pattern.hasMatch('12345678'), isTrue);
    expect(pattern.hasMatch('12345678901234567890'), isTrue);
    expect(pattern.hasMatch('1234567'), isFalse);
    expect(pattern.hasMatch('1234ABCD'), isFalse);
  });
}
);
    expect(pattern.hasMatch('12345678'), isTrue);
    expect(pattern.hasMatch('12345678901234567890'), isTrue);
    expect(pattern.hasMatch('1234567'), isFalse);
    expect(pattern.hasMatch('1234ABCD'), isFalse);
  });
}
