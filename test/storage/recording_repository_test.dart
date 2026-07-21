import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:baby_monitor/storage/recording_repository.dart';

void main() {
  test('lists and deletes clips in the directory', () async {
    final dir = await Directory.systemTemp.createTemp('clips');
    final repo = RecordingRepository(dir);
    final path = repo.newClipPath();
    await File(path).writeAsBytes([1, 2, 3]);
    expect((await repo.listClips()).length, 1);
    await repo.delete(path);
    expect((await repo.listClips()).length, 0);
  });
}
