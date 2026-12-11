import 'package:flutter/material.dart';

import '../../../core/presentation/short_id.dart';
import '../../../core/theme/app_theme.dart';
import '../domain/models/delivery_models.dart';
import 'delivery_offers_view_model.dart';

class DeliveryOfferCard extends StatelessWidget {
  const DeliveryOfferCard({
    required this.offer,
    required this.isProcessing,
    required this.onAccept,
    required this.onReject,
    required this.remaining,
    this.expired = false,
    super.key,
  });

  final DeliveryOffer offer;
  final bool isProcessing;

  /// Time left until expiresAt. At zero the offer is shown as expired.
  final Duration remaining;

  /// The offer expired even if [remaining] is not zero yet (the backend
  /// said so).
  final bool expired;

  bool get _expired => expired || remaining <= Duration.zero;
  final VoidCallback onAccept;
  final VoidCallback onReject;

  @override
  Widget build(BuildContext context) => Card(
    key: Key('offer-${offer.id}'),
    color: _expired ? AppColors.canvas : null,
    margin: const EdgeInsets.only(bottom: 12),
    elevation: 0,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: const BorderSide(color: AppColors.line),
    ),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.storefront_outlined, color: AppColors.orange),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  offer.pickup.label,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              Text(
                _money(offer.compensation),
                style: const TextStyle(
                  color: AppColors.orange,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          if (offer.roundNumber != null) ...[
            const SizedBox(height: 8),
            OfferRound(offer: offer),
          ],
          const SizedBox(height: 8),
          OfferCountdown(
            offerId: offer.id,
            remaining: remaining,
            expired: _expired,
          ),
          const SizedBox(height: 10),
          _RouteLine(
            icon: Icons.trip_origin,
            label: '${offer.pickup.building} · ${offer.pickup.label}',
          ),
          const SizedBox(height: 6),
          _RouteLine(
            icon: Icons.location_on_outlined,
            label: '${offer.dropoff.building} · ${offer.dropoff.label}',
          ),
          const SizedBox(height: 10),
          Text(
            '${offer.distanceMeters} m · ${offer.estimatedMinutes} min',
            style: const TextStyle(color: AppColors.muted, fontSize: 12),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  key: Key('reject-${offer.id}'),
                  onPressed: isProcessing || _expired ? null : onReject,
                  child: const Text('Rechazar'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(
                  key: Key('accept-${offer.id}'),
                  onPressed: isProcessing || _expired ? null : onAccept,
                  child: isProcessing
                      ? const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text('Aceptar'),
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

/// Second tap of the acceptance flow: the essential data again with the live
/// countdown. Returns true only if the courier confirms while the offer is
/// still valid; once it expires, «Confirmar» is disabled.
Future<bool> confirmOfferAcceptance(
  BuildContext context,
  DeliveryOffersViewModel viewModel,
  String offerId,
) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => ListenableBuilder(
      listenable: viewModel,
      builder: (context, _) {
        // Looked up by offerId only: the next round of the same order has
        // another offerId and never enables this confirmation.
        final offer = viewModel.offerById(offerId);
        final expired =
            offer == null ||
            viewModel.isExpiredId(offerId) ||
            viewModel.isExpired(offer);
        return AlertDialog(
          key: const Key('acceptOfferDialog'),
          title: const Text('¿Aceptar esta entrega?'),
          content: offer == null
              ? Text(
                  viewModel.isExpiredId(offerId)
                      ? 'Oferta vencida'
                      : 'Esta oferta ya no está disponible.',
                )
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (offer.roundNumber != null) ...[
                      OfferRound(offer: offer),
                      const SizedBox(height: 10),
                    ],
                    OfferCountdown(
                      offerId: offer.id,
                      remaining: viewModel.remaining(offer),
                      expired: expired,
                    ),
                    const SizedBox(height: 14),
                    _RouteLine(
                      icon: Icons.trip_origin,
                      label:
                          'Recojo: ${offer.pickup.building} · '
                          '${offer.pickup.label}',
                    ),
                    const SizedBox(height: 6),
                    _RouteLine(
                      icon: Icons.location_on_outlined,
                      label:
                          'Destino: ${offer.dropoff.building} · '
                          '${offer.dropoff.label}',
                    ),
                    const SizedBox(height: 6),
                    _RouteLine(
                      icon: Icons.straighten,
                      label:
                          '${offer.distanceMeters} m · '
                          '${offer.estimatedMinutes} min',
                    ),
                    const SizedBox(height: 6),
                    _RouteLine(
                      icon: Icons.payments_outlined,
                      label: 'Compensación: ${_money(offer.compensation)}',
                    ),
                  ],
                ),
          actions: [
            TextButton(
              key: const Key('cancelAcceptOffer'),
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              key: const Key('confirmAcceptOffer'),
              onPressed: expired
                  ? null
                  : () => Navigator.pop(dialogContext, true),
              child: const Text('Confirmar'),
            ),
          ],
        );
      },
    ),
  );
  if (confirmed != true) return false;
  // The tap and the expiry can fall in the same second: check once more.
  final offer = viewModel.offerById(offerId);
  return offer != null &&
      !viewModel.isExpiredId(offerId) &&
      !viewModel.isExpired(offer);
}

String _money(Money money) =>
    '${money.currency} ${money.amount.toStringAsFixed(2)}';

/// «Ronda N» next to the order reference, which is the same in every round
/// of the order. Only built when the backend sends roundNumber.
class OfferRound extends StatelessWidget {
  const OfferRound({required this.offer, super.key});
  final DeliveryOffer offer;

  @override
  Widget build(BuildContext context) => Row(
    key: Key('round-${offer.id}'),
    children: [
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: AppColors.orangeSoft,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          'Ronda ${offer.roundNumber}',
          style: const TextStyle(
            color: AppColors.orangeDark,
            fontWeight: FontWeight.w700,
            fontSize: 12,
          ),
        ),
      ),
      const SizedBox(width: 8),
      Text(
        'Pedido ${shortId(offer.orderId)}',
        style: const TextStyle(color: AppColors.muted, fontSize: 13),
      ),
    ],
  );
}

/// «Vence en mm:ss» while the offer is valid, «Oferta vencida» at zero.
class OfferCountdown extends StatelessWidget {
  const OfferCountdown({
    required this.offerId,
    required this.remaining,
    required this.expired,
    super.key,
  });

  final String offerId;
  final Duration remaining;
  final bool expired;

  @override
  Widget build(BuildContext context) {
    final urgent = !expired && remaining < const Duration(seconds: 30);
    final color = expired
        ? AppColors.error
        : urgent
        ? AppColors.orange
        : AppColors.muted;
    return Semantics(
      liveRegion: expired,
      child: Row(
        key: Key('countdown-$offerId'),
        children: [
          Icon(
            expired ? Icons.timer_off_outlined : Icons.timer_outlined,
            size: 17,
            color: color,
          ),
          const SizedBox(width: 6),
          Text(
            expired
                ? 'Oferta vencida'
                : 'Vence en ${formatCountdown(remaining)}',
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w700,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

/// `mm:ss`, rounding up so «00:00» only shows once the time is over.
String formatCountdown(Duration remaining) {
  if (remaining <= Duration.zero) return '00:00';
  final seconds = (remaining.inMilliseconds / 1000).ceil();
  String two(int value) => value.toString().padLeft(2, '0');
  return '${two(seconds ~/ 60)}:${two(seconds % 60)}';
}

class _RouteLine extends StatelessWidget {
  const _RouteLine({required this.icon, required this.label});
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(icon, size: 17, color: AppColors.muted),
      const SizedBox(width: 7),
      Expanded(child: Text(label, style: const TextStyle(fontSize: 13))),
    ],
  );
}
