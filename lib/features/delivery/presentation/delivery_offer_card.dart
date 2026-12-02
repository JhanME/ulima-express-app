import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../domain/models/delivery_models.dart';

class DeliveryOfferCard extends StatelessWidget {
  const DeliveryOfferCard({
    required this.offer,
    required this.isProcessing,
    required this.onAccept,
    required this.onReject,
    super.key,
  });

  final DeliveryOffer offer;
  final bool isProcessing;
  final VoidCallback onAccept;
  final VoidCallback onReject;

  @override
  Widget build(BuildContext context) => Card(
    key: Key('offer-${offer.id}'),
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
                '${offer.compensation.currency} '
                '${offer.compensation.amount.toStringAsFixed(2)}',
                style: const TextStyle(
                  color: AppColors.success,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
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
                  onPressed: isProcessing ? null : onReject,
                  child: const Text('Rechazar'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(
                  key: Key('accept-${offer.id}'),
                  onPressed: isProcessing ? null : onAccept,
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
