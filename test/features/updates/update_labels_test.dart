import 'package:field_notes/features/updates/update_wording.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the Settings update labels have no trailing dots', () {
    expect(updateNowLabel, 'Update now');
    expect(phoneUpdateLabel('1.13.0'), 'Update to 1.13.0');
  });
}
