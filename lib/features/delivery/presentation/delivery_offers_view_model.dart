import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/presentation/view_state.dart';
import '../domain/models/delivery_models.dart';
import '../domain/repositories/delivery_repository.dart';

class DeliveryOffersViewModel extends ChangeNotifier {
  DeliveryOffersViewModel(
    this._repository, {
    this.onSessionInvalid,
    DateTime Function()? now,
    String Function()? idempotencyKeyFactory,
  }) : _now = now ?? DateTime.now,
       _idempotencyKeyFactory = idempotencyKeyFactory ?? _defaultIdempotencyKey;

  final DeliveryRepository _repository;
  final Future<void> Function(int statusCode)? onSessionInvalid;
  final String Function() _idempotencyKeyFactory;
  final Set<String> _processingOfferIds = {};
  final Map<String, String> _idempotencyKeys = {};
  bool _disposed = false;
  final DateTime Function() _now;
  final Set<String> _retired = {};
  Timer? _poll;
  bool _loading = false;
  bool _reloadAfterConflict = false;

  ViewState state = ViewState.initial;
  List<DeliveryOffer> _offers = const [];
  List<DeliveryOffer> get offers {
    final now = _now();
    return _offers
        .where(
          (offer) =>
              offer.status == OfferStatus.pending &&
              offer.expiresAt.isAfter(now) &&
              !_retired.contains(offer.id),
        )
        .toList();
  }

  Delivery? activeDelivery;
  String? message;
  String? errorMessage;

  bool isProcessing(String offerId) => _processingOfferIds.contains(offerId);

  void startPolling() {
    if (_disposed || _poll != null) return;
    unawaited(load(background: true));
    _poll = Timer.periodic(const Duration(seconds: 10), (_) {
      unawaited(load(background: true));
    });
  }

  void stopPolling() {
    _poll?.cancel();
    _poll = null;
  }

  Future<void> load({bool background = false}) async {
    if (_disposed || _loading) return;
    _loading = true;
    if (!background || state == ViewState.initial) state = ViewState.loading;
    errorMessage = null;
    notifyListeners();
    try {
      _offers = await _repository.getOffers();
      state = offers.isEmpty ? ViewState.empty : ViewState.success;
    } on ApiException catch (error) {
      if (await _handleSessionError(error)) return;
      state = ViewState.error;
      errorMessage = _errorMessage(error, action: 'cargar las ofertas');
    } on Object {
      state = ViewState.error;
      errorMessage = 'No pudimos cargar las ofertas. Intenta nuevamente.';
    } finally {
      _loading = false;
      notifyListeners();
      if (_reloadAfterConflict) {
        _reloadAfterConflict = false;
        await load(background: true);
      }
    }
  }

  Future<Delivery?> accept(String offerId) async {
    if (isProcessing(offerId)) return null;
    _processingOfferIds.add(offerId);
    errorMessage = null;
    message = null;
    notifyListeners();
    try {
      final key = _idempotencyKeys.putIfAbsent(offerId, _idempotencyKeyFactory);
      final delivery = await _repository.acceptOffer(
        offerId: offerId,
        idempotencyKey: key,
      );
      activeDelivery = delivery;
      _retired.add(offerId);
      _idempotencyKeys.remove(offerId);
      state = offers.isEmpty ? ViewState.empty : ViewState.success;
      message = 'Asignación confirmada. La entrega ya está a tu cargo.';
      return delivery;
    } on ApiException catch (error) {
      if (error.statusCode == 409 && error.code == 'OFFER_ALREADY_ASSIGNED') {
        _retired.add(offerId);
        _idempotencyKeys.remove(offerId);
        state = offers.isEmpty ? ViewState.empty : ViewState.success;
        message = 'Otro repartidor aceptó esta oferta primero. La retiramos de tu lista.';
        notifyListeners();
        if (_loading) {
          _reloadAfterConflict = true;
        } else {
          await load(background: true);
        }
        return null;
      }
      if (await _handleSessionError(error)) return null;
      errorMessage = _errorMessage(error, action: 'aceptar la oferta');
      return null;
    } on Object {
      errorMessage = 'No pudimos aceptar la oferta. Intenta nuevamente.';
      return null;
    } finally {
      _processingOfferIds.remove(offerId);
      notifyListeners();
    }
  }

  Future<void> reject(String offerId) async {
    if (isProcessing(offerId)) return;
    _processingOfferIds.add(offerId);
    errorMessage = null;
    message = null;
    notifyListeners();
    try {
      await _repository.rejectOffer(offerId);
      _retired.add(offerId);
      _idempotencyKeys.remove(offerId);
      state = offers.isEmpty ? ViewState.empty : ViewState.success;
      message = 'Oferta rechazada.';
    } on ApiException catch (error) {
      if (error.statusCode == 409) {
        _retired.add(offerId);
        state = offers.isEmpty ? ViewState.empty : ViewState.success;
        message = 'La oferta ya no estaba disponible.';
      } else if (!await _handleSessionError(error)) {
        errorMessage = _errorMessage(error, action: 'rechazar la oferta');
      }
    } on Object {
      errorMessage = 'No pudimos rechazar la oferta. Intenta nuevamente.';
    } finally {
      _processingOfferIds.remove(offerId);
      notifyListeners();
    }
  }

  void clearActiveDelivery() {
    activeDelivery = null;
    notifyListeners();
  }

  void restoreActiveDelivery(Delivery delivery) {
    activeDelivery = delivery;
    notifyListeners();
  }

  Future<bool> _handleSessionError(ApiException error) async {
    if (_disposed) return true;
    final status = error.statusCode;
    if ((status != 401 && status != 403) || onSessionInvalid == null) {
      return false;
    }
    await onSessionInvalid!(status!);
    return true;
  }

  String _errorMessage(ApiException error, {required String action}) {
    if (error.code == 'TIMEOUT') {
      return 'La solicitud tardó demasiado. Revisa tu conexión y vuelve a intentar.';
    }
    return switch (error.statusCode) {
      429 =>
        'Hay demasiadas solicitudes. Espera un momento y vuelve a intentar.',
      500 => 'El servicio tuvo un problema al $action. Intenta nuevamente.',
      _ => error.message,
    };
  }

  static String _defaultIdempotencyKey() {
    final random = Random.secure().nextInt(1 << 32);
    return 'mobile-${DateTime.now().microsecondsSinceEpoch}-$random';
  }

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    stopPolling();
    _disposed = true;
    super.dispose();
  }
}
