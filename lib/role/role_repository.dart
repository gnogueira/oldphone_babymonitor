import 'package:shared_preferences/shared_preferences.dart';
import 'role.dart';

class RoleRepository {
  static const _key = 'role';
  final SharedPreferences _prefs;
  RoleRepository(this._prefs);

  Role? currentRole() {
    final v = _prefs.getString(_key);
    return switch (v) {
      'transmitter' => Role.transmitter,
      'receiver' => Role.receiver,
      _ => null,
    };
  }

  Future<void> setRole(Role role) => _prefs.setString(_key, role.name);
}
