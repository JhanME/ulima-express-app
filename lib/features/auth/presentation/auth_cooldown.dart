import 'dart:async';

class AuthCooldown {
  AuthCooldown(this._notify, {DateTime Function()? now})
    : _now = now ?? DateTime.now;

  final void Function() _notify;
  final DateTime Function() _now;
  final Map<Object, DateTime> _deadlines = {};
  Timer? _ticker;

  int seconds(Object action) {
    final remaining =
        _deadlines[action]?.difference(_now()).inMilliseconds ?? 0;
    return remaining <= 0 ? 0 : (remaining + 999) ~/ 1000;
  }

  void start(Object action, Duration wait) {
    if (wait <= Duration.zero) return;
    _deadlines[action] = _now().add(wait);
    _ticker ??= Timer.periodic(const Duration(seconds: 1), (_) {
      _deadlines.removeWhere((action, _) => seconds(action) == 0);
      if (_deadlines.isEmpty) {
        _ticker?.cancel();
        _ticker = null;
      }
      _notify();
    });
  }

  void dispose() => _ticker?.cancel();
}
