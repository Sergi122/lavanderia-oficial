import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/arranque/modulo.dart';
import '../../core/contrato/modelos/app_user.dart';
import 'pantallas/superadmin_home_screen.dart';
import 'pantallas/ticket_asistencia_screen.dart';

/// S9 · Administración de la plataforma (Emanuel).
final moduloPlataforma = Modulo(
  numero: 9,
  id: 'plataforma',
  nombre: 'Administración de la plataforma',
  responsable: 'Emanuel Velasco',
  rutas: [
    GoRoute(
      path: '/superadmin',
      builder: (_, _) => const SuperadminHomeScreen(),
    ),
    GoRoute(
      path: '/cliente/asistencia',
      builder: (_, _) => const TicketAsistenciaScreen(),
    ),
  ],
  entradas: const [
    EntradaModulo(
      'Panel del superadmin',
      '/superadmin',
      Icons.admin_panel_settings_outlined,
      {UserRole.superadmin},
    ),
    EntradaModulo(
      'Pedir asistencia',
      '/cliente/asistencia',
      Icons.support_agent_outlined,
      {UserRole.cliente, UserRole.empleado, UserRole.repartidor},
    ),
  ],
);
