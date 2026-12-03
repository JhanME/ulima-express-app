import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../domain/models/auth_session.dart';
import 'app_session_controller.dart';

class AppModeBar extends StatelessWidget implements PreferredSizeWidget {
  const AppModeBar({
    required this.user,
    required this.mode,
    required this.canUseCourier,
    required this.onChanged,
    required this.onLogout,
    this.onProfile,
    super.key,
  });

  final AuthUser user;
  final AppMode mode;
  final bool canUseCourier;
  final ValueChanged<AppMode> onChanged;
  final Future<void> Function() onLogout;
  final VoidCallback? onProfile;

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) => AppBar(
    title: const Text('UL Express'),
    leading: Center(
      child: Tooltip(
        message: 'Abrir perfil',
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            key: const Key('profileButton'),
            customBorder: const CircleBorder(),
            onTap: () => _openProfile(context),
            child: SizedBox.square(
              dimension: 48,
              child: Center(child: _AccountAvatar(user: user, radius: 19)),
            ),
          ),
        ),
      ),
    ),
  );

  Future<void> _openProfile(BuildContext context) async {
    final selected = await showModalBottomSheet<_ProfileAction>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.5,
      ),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      clipBehavior: Clip.antiAlias,
      builder: (sheetContext) => SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  _AccountAvatar(user: user, radius: 27),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          user.fullName,
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        Text(
                          user.email,
                          style: const TextStyle(color: AppColors.muted),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (onProfile != null)
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.person_outline),
                  title: const Text('Ver perfil'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () =>
                      Navigator.pop(sheetContext, _ProfileAction.profile),
                ),
              const Divider(height: 24),
              const Text(
                'Cambiar modo',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              _ModeOption(
                label: 'Modo Comprador',
                icon: Icons.shopping_bag_outlined,
                active: mode == AppMode.buying,
                onTap: () => Navigator.pop(sheetContext, _ProfileAction.buying),
              ),
              if (canUseCourier)
                _ModeOption(
                  label: 'Modo Repartidor',
                  icon: Icons.delivery_dining_outlined,
                  active: mode == AppMode.courier,
                  onTap: () =>
                      Navigator.pop(sheetContext, _ProfileAction.courier),
                ),
              const Divider(height: 12),
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.logout),
                title: const Text('Cerrar sesión'),
                onTap: () => Navigator.pop(sheetContext, _ProfileAction.logout),
              ),
            ],
          ),
        ),
      ),
    );
    if (selected == null || !context.mounted) return;
    if (selected == _ProfileAction.logout) {
      await onLogout();
      return;
    }
    if (selected == _ProfileAction.profile) {
      onProfile?.call();
      return;
    }
    final next = selected == _ProfileAction.courier
        ? AppMode.courier
        : AppMode.buying;
    if (next != mode) onChanged(next);
  }
}

enum _ProfileAction { buying, courier, logout, profile }

class _AccountAvatar extends StatelessWidget {
  const _AccountAvatar({required this.user, required this.radius});

  final AuthUser user;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final parts = user.fullName
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .toList();
    final initials = parts.isEmpty
        ? '?'
        : parts.length == 1
        ? parts.first.characters.first.toUpperCase()
        : (parts.first.characters.first +
                  parts[parts.length >= 4 ? parts.length - 2 : 1]
                      .characters
                      .first)
              .toUpperCase();
    final url = Uri.tryParse(user.photoUrl?.trim() ?? '');
    final hasPhoto =
        url != null && url.scheme == 'https' && url.host.isNotEmpty;
    return CircleAvatar(
      radius: radius,
      backgroundColor: AppColors.orangeSoft,
      foregroundColor: const Color(0xFF8A3508),
      foregroundImage: hasPhoto ? NetworkImage(url.toString()) : null,
      onForegroundImageError: hasPhoto ? (_, _) {} : null,
      child: Text(
        initials,
        style: const TextStyle(fontWeight: FontWeight.w700),
      ),
    );
  }
}

class _ModeOption extends StatelessWidget {
  const _ModeOption({
    required this.label,
    required this.icon,
    required this.active,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ListTile(
    dense: true,
    contentPadding: const EdgeInsets.symmetric(horizontal: 8),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    selected: active,
    selectedColor: const Color(0xFF8A3508),
    selectedTileColor: AppColors.orangeSoft,
    leading: Icon(icon),
    title: Text(label),
    trailing: active ? const Icon(Icons.check, semanticLabel: 'Activo') : null,
    onTap: onTap,
  );
}
