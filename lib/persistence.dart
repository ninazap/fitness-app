import 'package:flutter/services.dart';

/// Простое локальное хранилище: JSON-файл во внутренней папке приложения.
/// Реализовано через MethodChannel, чтобы не тянуть плагины и работать офлайн.
class Store {
  static const _channel = MethodChannel('tvoytrener/store');
  static String? _memory;

  static Future<String?> load() async {
    try {
      final value = await _channel.invokeMethod<String>('load');
      if (value != null) _memory = value;
      return value;
    } on MissingPluginException {
      return _memory;
    } on PlatformException {
      return _memory;
    }
  }

  static Future<void> save(String json) async {
    _memory = json;
    try {
      await _channel.invokeMethod<void>('save', json);
    } on MissingPluginException {
      // тесты и веб: остаёмся в памяти
    } on PlatformException {
      // диск недоступен — данные останутся в памяти до перезапуска
    }
  }

  static Future<void> clear() async {
    _memory = null;
    try {
      await _channel.invokeMethod<void>('clear');
    } on MissingPluginException {
      // no-op
    } on PlatformException {
      // no-op
    }
  }

  /// Сохранить JSON в «Загрузки» телефона (Android MediaStore).
  ///
  /// Возвращает путь/имя сохранённого файла либо null, если платформа
  /// недоступна (тесты, веб) или запись не удалась. Никакой сети:
  /// файл остаётся на устройстве, пока пользователь сам его не передаст.
  static Future<String?> export(String json, {required String fileName}) async {
    try {
      return await _channel.invokeMethod<String>('export', {
        'data': json,
        'name': fileName,
      });
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }
}
