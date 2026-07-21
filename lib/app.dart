import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'role/role.dart';
import 'role/providers.dart';
import 'role/role_repository.dart';
import 'role/role_selection_screen.dart';

class BabyMonitorApp extends ConsumerWidget {
  const BabyMonitorApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.watch(roleRepositoryProvider);
    return MaterialApp(
      title: 'Baby Monitor',
      home: _RoleGate(repo: repo),
    );
  }
}

class _RoleGate extends StatefulWidget {
  final RoleRepository repo;
  const _RoleGate({required this.repo});

  @override
  State<_RoleGate> createState() => _RoleGateState();
}

class _RoleGateState extends State<_RoleGate> {
  Role? _role;

  @override
  void initState() {
    super.initState();
    _role = widget.repo.currentRole();
  }

  void _select(Role role) {
    widget.repo.setRole(role);
    setState(() => _role = role);
  }

  @override
  Widget build(BuildContext context) {
    final role = _role;
    if (role == null) {
      return RoleSelectionScreen(onSelected: _select);
    }
    // Replaced by TransmitterScreen/ReceiverScreen in Tasks 18/19.
    return Scaffold(body: Center(child: Text('Role: ${role.name}')));
  }
}
