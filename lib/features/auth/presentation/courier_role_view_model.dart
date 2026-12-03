import 'package:flutter/foundation.dart';

import '../../../core/network/api_exception.dart';
import '../domain/models/auth_session.dart';
import '../domain/models/user_profile.dart';
import '../domain/repositories/courier_role_repository.dart';
import 'app_session_controller.dart';
import 'auth_cooldown.dart';

enum CourierRoleState {
  eligible,
  requesting,
  pending,
  approvedRelogin,
  courierActive,
}

class CourierRoleViewModel extends ChangeNotifier {
  CourierRoleViewModel(
    this._repository,
    this._controller,
    this._session, {
    this.now,
  });

  final CourierRoleRepository _repository;
  final AppSessionController _controller;
  final AuthSession _session;
  final DateTime Function()? now;
  late final _cooldown = AuthCooldown(notifyListeners, now: now);
  Future<void>? _initialization;
  CourierRoleRequest? pendingRequest;
  bool busy = false;
  bool _submitting = false;
  bool _disposed = false;
  String? errorMessage;
  String? traceId;

  String get _userId => _session.user.id;
  bool get _current =>
      !_disposed &&
      _controller.state == AppSessionState.signedIn &&
      _controller.session?.accessToken == _session.accessToken;
  int get retrySeconds => _cooldown.seconds('courier-role');

  CourierRoleState get state {
    if (_submitting) return CourierRoleState.requesting;
    if (_controller.canUseCourier) return CourierRoleState.courierActive;
    if (_controller.session?.user.courierEnabled == true) {
      return CourierRoleState.approvedRelogin;
    }
    return pendingRequest != null
        ? CourierRoleState.pending
        : CourierRoleState.eligible;
  }

  Future<void> initialize() => _initialization ??= _restorePending();

  Future<void> _restorePending() async {
    if (!_current) return;
    try {
      final request = await _repository.readPending(_userId);
      if (!_current) return;
      if (_controller.session?.user.courierEnabled == true) {
        if (request != null) await _forgetPending();
      } else {
        pendingRequest = request;
      }
    } on Exception {
      // The backend can recover an existing request through its idempotent POST.
    }
    if (_current && !busy) notifyListeners();
  }

  Future<void> refresh() => _run(_refreshProfile);

  Future<void> submit() => _run(() async {
    if (state != CourierRoleState.eligible) return;
    _submitting = true;
    notifyListeners();
    CourierRoleRequest request;
    try {
      request = await _repository.submit();
    } on ApiException catch (failure) {
      if (failure.statusCode != 409 ||
          failure.code != 'COURIER_ALREADY_ENABLED') {
        rethrow;
      }
      if (_current) await _refreshProfile();
      return;
    }
    // The request belongs to the original user even if the view was closed.
    if (_current) pendingRequest = request;
    try {
      await _repository.savePending(_userId, request);
    } on Exception {
      if (_current) {
        errorMessage = 'La solicitud fue enviada, pero no pudimos guardarla en este dispositivo.';
      }
    }
  });

  Future<void> _refreshProfile() async {
    final profile = await _repository.profile();
    if (!_current) return;
    _controller.applyProfile(profile);
    if (profile.courierEnabled) await _forgetPending();
  }

  Future<void> _forgetPending() async {
    pendingRequest = null;
    try {
      await _repository.clearPending(_userId);
    } on Exception {
      // The server capability takes precedence over stale local data.
    }
  }

  Future<void> relogin() => _run(() async {
    if (state != CourierRoleState.approvedRelogin) return;
    await _controller.signOut(rememberEmail: true);
  }, ignoreCooldown: true);

  Future<void> _run(
    Future<void> Function() action, {
    bool ignoreCooldown = false,
  }) async {
    if (!_current || busy || (!ignoreCooldown && retrySeconds > 0)) return;
    busy = true;
    errorMessage = null;
    traceId = null;
    notifyListeners();
    try {
      await initialize();
      if (_current) await action();
    } on ApiException catch (failure) {
      if (_current) {
        traceId = failure.traceId;
        if (failure.statusCode == 401) {
          await _controller.invalidate(401);
        } else {
          if (failure.statusCode == 429 && failure.retryAfter != null) {
            _cooldown.start('courier-role', failure.retryAfter!);
          }
          errorMessage = switch (failure.statusCode) {
            429 => 'Has realizado demasiados intentos.',
            _ => switch (failure.code) {
              'TIMEOUT' => 'La solicitud tardó demasiado.',
              'NETWORK_ERROR' => 'No pudimos conectarnos.',
              _ => 'No pudimos procesar la solicitud. Intenta nuevamente.',
            },
          };
        }
      }
    } on Exception {
      if (_current) {
        errorMessage = 'No pudimos procesar la solicitud. Intenta nuevamente.';
      }
    } finally {
      busy = false;
      _submitting = false;
      if (_current) notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _cooldown.dispose();
    super.dispose();
  }
}
