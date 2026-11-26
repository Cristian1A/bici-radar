/// [KeyValueStore] backed by `shared_preferences` (NFR-REL-01: the widget
/// renders the stored snapshot after process death or a reboot).
library;

import 'package:shared_preferences/shared_preferences.dart';

import '../data/snapshot_store.dart';

/// Uses [SharedPreferencesAsync], which reads the platform storage on every
/// call instead of caching. The widget is refreshed from background isolates
/// (WorkManager, widget taps), so a per-isolate cache could serve stale data.
class SharedPreferencesKeyValueStore implements KeyValueStore {
  SharedPreferencesKeyValueStore({SharedPreferencesAsync? preferences})
    : _prefs = preferences ?? SharedPreferencesAsync();

  /// Namespace for every key, so nothing collides with plugin entries.
  static const String prefix = 'biciradar.';

  final SharedPreferencesAsync _prefs;

  @override
  Future<String?> read(String key) => _prefs.getString('$prefix$key');

  @override
  Future<void> write(String key, String value) =>
      _prefs.setString('$prefix$key', value);

  @override
  Future<void> delete(String key) => _prefs.remove('$prefix$key');
}
