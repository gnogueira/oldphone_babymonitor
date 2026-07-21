import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'role_repository.dart';

/// Overridden in `main.dart` with a `RoleRepository` built from the
/// app-wide `SharedPreferences` instance.
final roleRepositoryProvider = Provider<RoleRepository>(
  (ref) => throw UnimplementedError('roleRepositoryProvider must be overridden in main()'),
);
