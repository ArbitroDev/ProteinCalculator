import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the LICENSE.md asset is identical to the root file', () {
    // The root file is the source; the copy is the asset bundled by the app.
    final root = File('../../LICENSE.md').readAsBytesSync();
    final copy = File('LICENSE.md').readAsBytesSync();
    expect(copy, root);
  });
}
