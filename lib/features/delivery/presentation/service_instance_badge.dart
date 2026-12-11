import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

/// Shows which delivery-service instance answered, from the
/// X-Delivery-Instance header. It is informative only: no app logic depends
/// on it. Without an answer or without the header it shows «Reconectando…».
class ServiceInstanceBadge extends StatelessWidget {
  const ServiceInstanceBadge({
    required this.instance,
    this.reconnecting = false,
    super.key,
  });

  static const primary = 'delivery-primary';
  static const backup = 'delivery-backup';

  final String? instance;
  final bool reconnecting;

  @override
  Widget build(BuildContext context) {
    final known = !reconnecting && (instance == primary || instance == backup);
    final isBackup = known && instance == backup;
    final label = !known
        ? 'Reconectando…'
        : isBackup
        ? 'Servicio de contingencia'
        : 'Servicio principal';
    final color = !known
        ? AppColors.muted
        : isBackup
        ? AppColors.orange
        : AppColors.success;
    final background = !known
        ? AppColors.canvas
        : isBackup
        ? AppColors.orangeSoft
        : AppColors.successSoft;
    return Semantics(
      liveRegion: true,
      child: ListTile(
        key: const Key('serviceInstanceBadge'),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        tileColor: background,
        leading: Icon(known ? Icons.dns_outlined : Icons.sync, color: color),
        title: Text(label),
        subtitle: const Text('Servicio de seguimiento'),
      ),
    );
  }
}
