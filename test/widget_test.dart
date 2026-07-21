import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:baby_monitor/app.dart';
import 'package:baby_monitor/role/providers.dart';
import 'package:baby_monitor/role/role_repository.dart';

void main() {
  testWidgets('shows role selection when no role is saved', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(ProviderScope(
      overrides: [
        roleRepositoryProvider.overrideWithValue(RoleRepository(prefs)),
      ],
      child: const BabyMonitorApp(),
    ));

    expect(find.text('This is the crib camera'), findsOneWidget);
    expect(find.text('This is the parent viewer'), findsOneWidget);
  });

  testWidgets('selecting a role routes past the selection screen',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(ProviderScope(
      overrides: [
        roleRepositoryProvider.overrideWithValue(RoleRepository(prefs)),
      ],
      child: const BabyMonitorApp(),
    ));

    await tester.tap(find.text('This is the crib camera'));
    await tester.pump();

    expect(find.text('This is the crib camera'), findsNothing);
    expect(find.text('Role: transmitter'), findsOneWidget);
  });
}
