import 'package:flutter/material.dart';

import 'app_session_controller.dart';

class AppModeSwitcher extends StatelessWidget {
  const AppModeSwitcher({
    required this.mode,
    required this.canUseCourier,
    required this.onChanged,
    super.key,
  });

  final AppMode mode;
  final bool canUseCourier;
  final ValueChanged<AppMode> onChanged;

  @override
  Widget build(BuildContext context) {
    final segments = <ButtonSegment<AppMode>>[
      const ButtonSegment(
        value: AppMode.buying,
        icon: Icon(Icons.shopping_bag_outlined),
        label: Text('Comprar'),
      ),
      if (canUseCourier)
        const ButtonSegment(
          value: AppMode.courier,
          icon: Icon(Icons.pedal_bike_rounded),
          label: Text('Repartir'),
        ),
    ];

    return SizedBox(
      width: double.infinity,
      child: SegmentedButton<AppMode>(
        key: const Key('appModeSwitcher'),
        segments: segments,
        selected: {mode},
        showSelectedIcon: false,
        onSelectionChanged: (selection) => onChanged(selection.first),
      ),
    );
  }
}
