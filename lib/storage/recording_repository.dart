import 'dart:io';

class RecordingRepository {
  final Directory dir;
  RecordingRepository(this.dir);

  String newClipPath() =>
      '${dir.path}/clip_${DateTime.now().millisecondsSinceEpoch}.mp4';

  Future<List<String>> listClips() async {
    final files = await dir
        .list()
        .where((e) => e is File && e.path.endsWith('.mp4'))
        .map((e) => e.path)
        .toList();
    files.sort();
    return files;
  }

  Future<void> delete(String path) async {
    final f = File(path);
    if (await f.exists()) await f.delete();
  }
}
