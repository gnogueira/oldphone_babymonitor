import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'app.dart';
import 'role/providers.dart';
import 'role/role_repository.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  runApp(ProviderScope(
    overrides: [
      roleRepositoryProvider.overrideWithValue(RoleRepository(prefs)),
    ],
    child: const BabyMonitorApp(),
  ));
}
