import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/arranque/modulo.dart';
import '../../core/contrato/modelos/app_user.dart';
import 'pantallas/repartidor_home_screen.dart';

/// S7 · Gestión de reparto a domicilio (Paulo).
final moduloReparto = Modulo(
  numero: 7,
  id: 'reparto',
  nombre: 'Gestión de reparto a domicilio',
  responsable: 'Paulo Ferrufino',
  rutas: [
    GoRoute(
      path: '/repartidor',
      builder: (_, _) => const RepartidorHomeScreen(),
    ),
  ],
  entradas: const [
    EntradaModulo(
      'Panel del repartidor',
      '/repartidor',
      Icons.delivery_dining_outlined,
      {UserRole.repartidor},
    ),
  ],
);
