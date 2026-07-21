import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:baby_monitor/role/role.dart';
import 'package:baby_monitor/role/role_repository.dart';

void main() {
  test('returns null when no role saved', () async {
    SharedPreferences.setMockInitialValues({});
    final repo = RoleRepository(await SharedPreferences.getInstance());
    expect(repo.currentRole(), null);
  });
  test('persists and reads back the role', () async {
    SharedPreferences.setMockInitialValues({});
    final repo = RoleRepository(await SharedPreferences.getInstance());
    await repo.setRole(Role.transmitter);
    expect(repo.currentRole(), Role.transmitter);
  });
}
