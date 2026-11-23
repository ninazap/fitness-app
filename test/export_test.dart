import 'package:fitness_app/persistence.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('tvoytrener/store');

  test('Store.export передаёт JSON и имя файла в платформенный канал', () async {
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    MethodCall? captured;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'export') {
        captured = call;
        return 'Загрузки/TvoyTrener/test.json';
      }
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

    final path = await Store.export('{"schema":1}', fileName: 'test.json');
    expect(path, 'Загрузки/TvoyTrener/test.json');
    expect(captured, isNotNull);
    final arguments = captured!.arguments as Map<dynamic, dynamic>;
    expect(arguments['name'], 'test.json');
    expect(arguments['data'], '{"schema":1}');
  });

  test('Store.export возвращает null, если платформа недоступна', () async {
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      throw PlatformException(code: 'export_failed', message: 'disk full');
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

    final path = await Store.export('{}', fileName: 'test.json');
    expect(path, isNull);
  });
}
