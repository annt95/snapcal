import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:snapcal/core/platform/platform_channel.dart';
import 'package:snapcal/core/platform/url_opener.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final calls = <MethodCall>[];
  var channelResult = true;
  var throwError = false;

  setUp(() {
    calls.clear();
    channelResult = true;
    throwError = false;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(platformChannel, (call) async {
          calls.add(call);
          if (throwError) throw PlatformException(code: 'ERR');
          return channelResult;
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(platformChannel, null);
  });

  test('opens https URLs over snapcal/platform', () async {
    const opener = UrlOpener();
    expect(await opener.openUrl(kPlaySubscriptionsUrl), isTrue);
    expect(calls, hasLength(1));
    expect(calls.single.method, 'openUrl');
    expect(calls.single.arguments, kPlaySubscriptionsUrl);
  });

  test(
    'rejects non-https and empty-host URLs without touching the platform channel',
    () async {
      const opener = UrlOpener();
      expect(await opener.openUrl('http://example.com'), isFalse);
      expect(await opener.openUrl('file:///etc/passwd'), isFalse);
      expect(await opener.openUrl('https://'), isFalse);
      expect(await opener.openUrl('https:///no-host'), isFalse);
      expect(await opener.openUrl('not a url'), isFalse);
      expect(calls, isEmpty);
    },
  );

  test('returns false when Android has no handler or channel throws', () async {
    const opener = UrlOpener();
    channelResult = false;
    expect(await opener.openUrl(kPlaySubscriptionsUrl), isFalse);

    throwError = true;
    expect(await opener.openUrl(kPlaySubscriptionsUrl), isFalse);
  });
}
