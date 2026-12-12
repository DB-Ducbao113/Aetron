import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'export_device_snapshot.dart' as exporter;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('Export copied Field owner data without editing Isar', () async {
    final documents = Platform.environment['AETRON_FIELD_SNAPSHOT_DOCUMENTS'];
    final output = Platform.environment['AETRON_FIELD_SNAPSHOT_OUTPUT'];
    if (documents == null || output == null) {
      fail(
        'Set AETRON_FIELD_SNAPSHOT_DOCUMENTS and AETRON_FIELD_SNAPSHOT_OUTPUT',
      );
    }
    await exporter.main([documents, '2026-12-12', output]);
    expect(File(output).existsSync(), true);
  });
}
