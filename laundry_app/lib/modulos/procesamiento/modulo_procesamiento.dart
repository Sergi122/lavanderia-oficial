import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/arranque/modulo.dart';
import '../../core/contrato/modelos/app_user.dart';
import '../../core/contrato/modelos/lavanderia.dart';
import '../../core/contrato/modelos/pedido.dart';
import 'pantallas/employee_home_screen.dart';
import 'pantallas/pedido_presencial_screen.dart';
import 'pantallas/registrar_prendas_screen.dart';

/// S10 · Procesamiento de pedidos en la lavandería (Milen).
final moduloProcesamiento = Modulo(
  numero: 10,
  id: 'procesamiento',
  nombre: 'Procesamiento de pedidos en la lavandería',
  responsable: 'Milen Aliaga',
  rutas: [
    GoRoute(path: '/empleado', builder: (_, _) => const EmployeeHomeScreen()),
    // HU-20: pedido de un cliente que llegó al local (buscado por carnet).
    for (final rol in const ['empleado', 'admin'])
      GoRoute(
        path: '/$rol/presencial',
        builder: (_, _) => const PedidoPresencialScreen(),
      ),
    // Puerta abrirRegistrarPrendas (core/routing/rutas_modulos.dart).
    for (final rol in const ['cliente', 'empleado', 'admin'])
      GoRoute(
        path: '/$rol/prendas',
        builder: (_, state) {
          final x = state.extra as ({Pedido? pedido, Lavanderia? lavanderia})?;
          return RegistrarPrendasScreen(
            pedido: x?.pedido,
            lavanderia: x?.lavanderia,
          );
        },
      ),
  ],
  entradas: const [
    EntradaModulo(
      'Panel del empleado',
      '/empleado',
      Icons.local_laundry_service_outlined,
      {UserRole.empleado},
    ),
    EntradaModulo(
      'Pedido en el mostrador',
      '/{rol}/presencial',
      Icons.badge_outlined,
      {UserRole.empleado, UserRole.admin},
    ),
    EntradaModulo(
      'Registrar prendas (IA)',
      '/{rol}/prendas',
      Icons.checkroom_outlined,
      {UserRole.empleado, UserRole.admin, UserRole.cliente},
    ),
  ],
);
