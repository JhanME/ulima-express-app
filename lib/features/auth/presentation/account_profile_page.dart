import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../domain/models/auth_session.dart';
import 'courier_role_view_model.dart';

class AccountProfilePage extends StatelessWidget {
  const AccountProfilePage({
    required this.user,
    required this.onBack,
    super.key,
  });

  final AuthUser user;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<CourierRoleViewModel>();
    final canAct = !vm.busy && vm.retrySeconds == 0;
    final state = vm.state;
    final (title, description, icon) = switch (state) {
      CourierRoleState.eligible || CourierRoleState.requesting => (
        '¿Quieres ser repartidor?',
        'Realiza entregas dentro del campus en tus tiempos libres. Tu solicitud será revisada antes de habilitar el modo Repartir.',
        Icons.delivery_dining_outlined,
      ),
      CourierRoleState.pending => (
        'Solicitud enviada',
        'Tu solicitud está pendiente de aprobación.',
        Icons.schedule_outlined,
      ),
      CourierRoleState.approvedRelogin => (
        '¡Tu solicitud fue aprobada!',
        'Vuelve a iniciar sesión para activar el modo Repartir.',
        Icons.check_circle_outline,
      ),
      CourierRoleState.courierActive => (
        'Modo repartidor habilitado',
        'Puedes elegir Repartir desde el selector de modos.',
        Icons.delivery_dining_outlined,
      ),
    };

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) onBack();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: BackButton(onPressed: onBack),
          title: const Text('Perfil'),
        ),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            children: [
              Text(
                user.fullName,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              Text(user.email, style: const TextStyle(color: AppColors.muted)),
              const SizedBox(height: 26),
              Text(
                'Modo repartidor',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 10),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(icon, color: AppColors.orange),
                      const SizedBox(height: 8),
                      Text(
                        title,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 6),
                      Text(description),
                      if (vm.busy) ...[
                        const SizedBox(height: 12),
                        const LinearProgressIndicator(
                          semanticsLabel: 'Procesando solicitud',
                        ),
                      ],
                      if (vm.errorMessage case final message?)
                        Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: Semantics(
                            liveRegion: true,
                            child: Text(
                              vm.retrySeconds > 0
                                  ? '$message Intenta nuevamente en ${vm.retrySeconds} s.'
                                  : message,
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.error,
                              ),
                            ),
                          ),
                        ),
                      const SizedBox(height: 14),
                      if (state == CourierRoleState.eligible ||
                          state == CourierRoleState.requesting)
                        FilledButton(
                          key: const Key('requestCourierRole'),
                          onPressed: canAct ? vm.submit : null,
                          child: const Text('Solicitar ser repartidor'),
                        ),
                      if (state == CourierRoleState.approvedRelogin)
                        FilledButton(
                          onPressed: vm.busy ? null : vm.relogin,
                          child: const Text(
                            'Cerrar sesión e iniciar nuevamente',
                          ),
                        ),
                      if (state == CourierRoleState.pending ||
                          vm.errorMessage != null)
                        OutlinedButton(
                          onPressed: canAct ? vm.refresh : null,
                          child: const Text('Actualizar estado'),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
