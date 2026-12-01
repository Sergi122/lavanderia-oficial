import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../arranque/modulo.dart';
import '../widgets/ui_mock.dart';

/// Barra inferior del cliente de los wireframes: Inicio · Pedidos · Soporte · Perfil.
/// Cuando un módulo corre solo, solo salen las pestañas de los módulos que hay.
class NavegacionCliente extends ConsumerWidget {
  /// 0 Inicio · 1 Pedidos · 2 Soporte · 3 Perfil.
  final int actual;
  const NavegacionCliente({super.key, required this.actual});

  static const _pestanas = [
    (
      ruta: '/cliente',
      icono: Icons.home_outlined,
      elegido: Icons.home_outlined,
      texto: 'Inicio',
    ),
    (
      ruta: '/cliente/pedidos',
      icono: Icons.inventory_2_outlined,
      elegido: Icons.inventory_2_outlined,
      texto: 'Pedidos',
    ),
    (
      ruta: '/cliente/asistencia',
      icono: Icons.headset_mic_outlined,
      elegido: Icons.headset_mic_outlined,
      texto: 'Soporte',
    ),
    (
      ruta: '/cliente/perfil',
      icono: Icons.person_outline_rounded,
      elegido: Icons.person_outline_rounded,
      texto: 'Perfil',
    ),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rutas = ref.watch(rutasActivasProvider);
    final visibles = [
      for (var i = 0; i < _pestanas.length; i++)
        if (rutas.tiene(_pestanas[i].ruta)) i,
    ];
    // NavigationBar necesita al menos dos pestañas.
    if (visibles.length < 2) return const SizedBox.shrink();
    final seleccion = visibles.indexOf(actual);

    return NavMock(
      actual: seleccion < 0 ? 0 : seleccion,
      onElegir: (pos) {
        final i = visibles[pos];
        if (i == actual) return;
        if (i == 0) {
          context.go('/cliente');
        } else {
          context.push(_pestanas[i].ruta);
        }
      },
      items: [
        for (final i in visibles)
          (icono: _pestanas[i].icono, texto: _pestanas[i].texto),
      ],
    );
  }
}
