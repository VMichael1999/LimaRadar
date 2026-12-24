import 'package:shared_preferences/shared_preferences.dart';

/// Almacén clave-valor mínimo (para poder probar sin plataforma).
abstract class KeyValueStore {
  Future<int?> getInt(String key);
  Future<void> setInt(String key, int value);
  Future<List<String>?> getStringList(String key);
  Future<void> setStringList(String key, List<String> value);
  Future<void> remove(String key);
}

class SharedPreferencesStore implements KeyValueStore {
  SharedPreferencesStore([SharedPreferencesAsync? prefs])
    : _prefs = prefs ?? SharedPreferencesAsync();

  final SharedPreferencesAsync _prefs;

  @override
  Future<int?> getInt(String key) => _prefs.getInt(key);

  @override
  Future<void> setInt(String key, int value) => _prefs.setInt(key, value);

  @override
  Future<List<String>?> getStringList(String key) => _prefs.getStringList(key);

  @override
  Future<void> setStringList(String key, List<String> value) =>
      _prefs.setStringList(key, value);

  @override
  Future<void> remove(String key) => _prefs.remove(key);
}

class InMemoryStore implements KeyValueStore {
  final Map<String, int> values = {};
  final Map<String, List<String>> lists = {};

  @override
  Future<int?> getInt(String key) async => values[key];

  @override
  Future<void> setInt(String key, int value) async => values[key] = value;

  @override
  Future<List<String>?> getStringList(String key) async => lists[key];

  @override
  Future<void> setStringList(String key, List<String> value) async =>
      lists[key] = List.of(value);

  @override
  Future<void> remove(String key) async {
    values.remove(key);
    lists.remove(key);
  }
}
