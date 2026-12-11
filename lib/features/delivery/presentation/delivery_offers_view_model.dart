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
  Timer? _slowLoad;
  bool _loading = false;

  /// The offers service is failing over. The last offers stay on screen and
  /// the next poll retries.
  bool reconnecting = false;
  bool _reloadAfterConflict = false;

  /// How long an expired offer stays on screen as «Oferta vencida» before it
  /// is removed, so the courier sees why it disappears.
  static const expiredGrace = Duration(seconds: 5);

  /// Offers the backend reported as expired (409 OFFER_EXPIRED) and when, in
  /// case the phone clock still counts them as valid.
  final Map<String, DateTime> _expiredByServer = {};
  Timer? _tick;

  ViewState state = ViewState.initial;
  List<DeliveryOffer> _offers = const [];

  /// Offers on screen: pending ones and those that expired less than
  /// [expiredGrace] ago, in the order the backend sent them.
  List<DeliveryOffer> get offers {
    final now = _now();
    return _offers
        .where(
          (offer) =>
              (offer.status == OfferStatus.pending ||
                  offer.status == OfferStatus.expired) &&
              !_retired.contains(offer.id) &&
              now.isBefore(_expiry(offer).add(expiredGrace)),
        )
        .toList();
  }

  DeliveryOffer? offerById(String offerId) {
    for (final offer in offers) {
      if (offer.id == offerId) return offer;
    }
    return null;
  }

  /// Time left to accept, from the backend's expiresAt. It never restarts on
  /// a refresh because it is always derived from that timestamp.
  Duration remaining(DeliveryOffer offer) {
    final left = _expiry(offer).difference(_now());
    return left.isNegative ? Duration.zero : left;
  }

  /// Once an offerId is seen expired it stays expired: a later response
  /// (for example the next round of the same order) can never unlock it.
  bool isExpired(DeliveryOffer offer) {
    if (_seenExpired.contains(offer.id)) return true;
    final expired =
        offer.status == OfferStatus.expired ||
        remaining(offer) == Duration.zero;
    if (expired) _seenExpired.add(offer.id);
    return expired;
  }

  bool isExpiredId(String offerId) => _seenExpired.contains(offerId);
  final Set<String> _seenExpired = {};

  DateTime _expiry(DeliveryOffer offer) {
    final server = _expiredByServer[offer.id];
    return server != null && server.isBefore(offer.expiresAt)
        ? server
        : offer.expiresAt;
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
    // Repaints the countdowns once per second while there are offers.
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_offers.isNotEmpty) notifyListeners();
    });
  }

  void stopPolling() {
    _poll?.cancel();
    _poll = null;
    _tick?.cancel();
    _tick = null;
    _retry?.cancel();
  }

  Future<void> load({bool background = false}) async {
    if (_disposed || _loading) return;
    _loading = true;
    if (!background || state == ViewState.initial) state = ViewState.loading;
    errorMessage = null;
    notifyListeners();
    // GETs are retried by ApiClient for a few seconds during a failover; a
    // slow answer is shown as a reconnection meanwhile.
    _slowLoad = Timer(_slowAfter, () {
      if (_loading && !reconnecting) {
        reconnecting = true;
        notifyListeners();
      }
    });
    try {
      _offers = _keepRecentlyExpired(await _repository.getOffers());
      reconnecting = false;
      state = offers.isEmpty ? ViewState.empty : ViewState.success;
    } on ApiException catch (error) {
      if (await _handleSessionError(error)) return;
      if (error.isTransient) {
        // Keep the list (or the spinner on the first load) and retry soon.
        reconnecting = true;
        _scheduleRetry();
      } else {
        reconnecting = false;
        state = ViewState.error;
        errorMessage = _errorMessage(error, action: 'cargar las ofertas');
      }
    } on Object {
      reconnecting = false;
      state = ViewState.error;
      errorMessage = 'No pudimos cargar las ofertas. Intenta nuevamente.';
    } finally {
      _slowLoad?.cancel();
      _loading = false;
      notifyListeners();
      if (_reloadAfterConflict) {
        _reloadAfterConflict = false;
        await load(background: true);
      }
    }
  }

  /// The backend stops listing an offer once it expires. Keep it for the
  /// grace period so it turns into «Oferta vencida» instead of vanishing.
  List<DeliveryOffer> _keepRecentlyExpired(List<DeliveryOffer> fresh) {
    final ids = {for (final offer in fresh) offer.id};
    final now = _now();
    final kept = _offers.where(
      (offer) =>
          !ids.contains(offer.id) &&
          isExpired(offer) &&
          now.isBefore(_expiry(offer).add(expiredGrace)),
    );
    return [...fresh, ...kept];
  }

  static const _slowAfter = Duration(milliseconds: 1500);
  static const _reconnectRetry = Duration(seconds: 3);
  Timer? _retry;

  void _scheduleRetry() {
    // Only while the screen polls: a hidden app does not retry.
    if (_disposed || _poll == null || _retry?.isActive == true) return;
    _retry = Timer(_reconnectRetry, () {
      if (reconnecting) unawaited(load(background: true));
    });
  }

  Future<Delivery?> accept(String offerId) async {
    if (isProcessing(offerId)) return null;
    final offer = offerById(offerId);
    if (offer == null || isExpired(offer)) {
      // Never send the request for an offer the courier sees as expired.
      errorMessage = null;
      message = 'Oferta vencida. Ya no se puede aceptar.';
      notifyListeners();
      return null;
    }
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
      if (error.statusCode == 409 && error.code == 'OFFER_EXPIRED') {
        // Expired while the request was in flight: stay on this screen and
        // show the card as expired for the grace period.
        _expiredByServer[offerId] = _now();
        _idempotencyKeys.remove(offerId);
        message = 'Oferta vencida. Ya no se puede aceptar.';
        return null;
      }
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
      // On a transient failure the Idempotency-Key is kept: a new attempt
      // cannot assign the offer twice.
      errorMessage = error.isTransient
          ? 'El servicio se está reconectando. Vuelve a aceptar la oferta en '
                'unos segundos.'
          : _errorMessage(error, action: 'aceptar la oferta');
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
        errorMessage = error.isTransient
            ? 'El servicio se está reconectando. Intenta rechazarla en unos '
                  'segundos.'
            : _errorMessage(error, action: 'rechazar la oferta');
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
    _tick?.cancel();
    _slowLoad?.cancel();
    _retry?.cancel();
    _disposed = true;
    super.dispose();
  }
}
