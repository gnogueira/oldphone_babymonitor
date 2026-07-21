class Result<T> {
  final T? _value;
  final String? _error;
  final bool isOk;
  const Result._(this._value, this._error, this.isOk);
  factory Result.ok(T value) => Result._(value, null, true);
  factory Result.err(String message) => Result._(null, message, false);
  T? get valueOrNull => _value;
  String? get errorOrNull => _error;
}
