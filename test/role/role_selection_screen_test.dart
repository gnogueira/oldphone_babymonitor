import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:baby_monitor/role/role.dart';
import 'package:baby_monitor/role/role_selection_screen.dart';

void main() {
  testWidgets('tapping a role invokes onSelected', (tester) async {
    Role? picked;
    await tester.pumpWidget(MaterialApp(
      home: RoleSelectionScreen(onSelected: (r) => picked = r),
    ));
    await tester.tap(find.text('This is the crib camera'));
    await tester.pump();
    expect(picked, Role.transmitter);
  });
}
