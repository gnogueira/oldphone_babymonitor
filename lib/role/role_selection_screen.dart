import 'package:flutter/material.dart';
import 'role.dart';

class RoleSelectionScreen extends StatelessWidget {
  final void Function(Role) onSelected;
  const RoleSelectionScreen({super.key, required this.onSelected});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Set up this phone')),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              FilledButton(
                onPressed: () => onSelected(Role.transmitter),
                child: const Text('This is the crib camera'),
              ),
              const SizedBox(height: 16),
              FilledButton.tonal(
                onPressed: () => onSelected(Role.receiver),
                child: const Text('This is the parent viewer'),
              ),
            ],
          ),
        ),
      );
}
