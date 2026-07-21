enum ConnStatus { connecting, connected, reconnecting, failed }

class Backoff {
  final Duration base;
  final Duration max;
  int _attempt = 0;
  Backoff({required this.base, required this.max});

  Duration next() {
    final ms = base.inMilliseconds * (1 << _attempt);
    _attempt++;
    final capped = ms > max.inMilliseconds ? max.inMilliseconds : ms;
    return Duration(milliseconds: capped);
  }

  void reset() => _attempt = 0;
}
