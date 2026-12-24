import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:snapcal/core/platform/document_saver.dart';
import 'package:snapcal/core/platform/platform_channel.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  Future<SaveDocumentResult> save() => const DocumentSaver().save(
    name: 'log.csv',
    mimeType: 'text/csv',
    text: '\uFEFFPhở',
  );

  tearDown(() => messenger.setMockMethodCallHandler(platformChannel, null));

  test('sends the name, type and bytes; true means saved', () async {
    final calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(platformChannel, (call) async {
      calls.add(call);
      return true;
    });
    expect(await save(), SaveDocumentResult.saved);
    expect(calls.single.method, 'saveDocument');
    expect(calls.single.arguments, {
      'name': 'log.csv',
      'mimeType': 'text/csv',
      'bytes': [0xEF, 0xBB, 0xBF, 0x50, 0x68, 0xE1, 0xBB, 0x9F],
    });
  });

  test('false or no answer means the user backed out', () async {
    for (final answer in [false, null]) {
      messenger.setMockMethodCallHandler(
        platformChannel,
        (call) async => answer,
      );
      expect(await save(), SaveDocumentResult.cancelled);
    }
  });

  test('a platform error or a missing handler is a failure', () async {
    messenger.setMockMethodCallHandler(
      platformChannel,
      (call) async => throw PlatformException(code: 'failed'),
    );
    expect(await save(), SaveDocumentResult.failed);

    messenger.setMockMethodCallHandler(platformChannel, null);
    expect(await save(), SaveDocumentResult.failed);
  });
}
