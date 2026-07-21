import 'dart:math';

const _alphabet =
    'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789';
final _rng = Random.secure();

String generateId(int length) => List.generate(
      length,
      (_) => _alphabet[_rng.nextInt(_alphabet.length)],
    ).join();
