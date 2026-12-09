import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:animediabrah/core/platform/shared_link_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('test/share');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  tearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
  });

  test('reads and normalizes the launching share', () async {
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'getInitialShare');
      return 'Shared from a browser: https://example.com/manga/lantern!';
    });

    final service = SharedLinkService(methodChannel: channel, supported: true);

    expect(
      await service.initialLink(),
      Uri.parse('https://example.com/manga/lantern'),
    );
  });

  test('ignores shares that contain no web address', () async {
    messenger.setMockMethodCallHandler(channel, (call) async => 'just text');

    final service = SharedLinkService(methodChannel: channel, supported: true);

    expect(await service.initialLink(), isNull);
  });

  test('unsupported platforms do not touch the platform channels', () async {
    messenger.setMockMethodCallHandler(channel, (call) async {
      fail('The share channel should not be called on desktop.');
    });

    final service = SharedLinkService(methodChannel: channel, supported: false);

    expect(await service.initialLink(), isNull);
    expect(await service.links().isEmpty, isTrue);
  });
}
