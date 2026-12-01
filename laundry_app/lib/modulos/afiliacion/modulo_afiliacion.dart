import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/arranque/modulo.dart';
import '../../core/contrato/modelos/app_user.dart';
import '../../core/verificacion/paso_identidad.dart';
import 'pantallas/abrir_lavanderia_screen.dart';
import 'pantallas/postular_repartidor_screen.dart';
import 'pantallas/solicitudes_afiliacion_screen.dart';

/// S8 · Afiliación de lavanderías y repartidores (Luis).
final moduloAfiliacion = Modulo(
  numero: 8,
  id: 'afiliacion',
  nombre: 'Afiliación de lavanderías y repartidores',
  responsable: 'Luis Dorado',
  rutas: [
    GoRoute(
      path: '/cliente/abrir-lavanderia',
      builder: (_, state) => AbrirLavanderiaScreen(
        identidadInicial: state.extra as VerificacionIdentidad?,
      ),
    ),
    GoRoute(
      path: '/cliente/postular-repartidor',
      builder: (_, state) => PostularRepartidorScreen(
        identidadInicial: state.extra as VerificacionIdentidad?,
      ),
    ),
    GoRoute(
      path: '/superadmin/solicitudes',
      builder: (_, _) => const SolicitudesAfiliacionScreen(),
    ),
  ],
  entradas: const [
    EntradaModulo(
      'Abrir mi lavandería',
      '/cliente/abrir-lavanderia',
      Icons.storefront_outlined,
      {UserRole.cliente},
    ),
    EntradaModulo(
      'Postular como repartidor',
      '/cliente/postular-repartidor',
      Icons.two_wheeler_outlined,
      {UserRole.cliente},
    ),
    EntradaModulo(
      'Solicitudes de afiliación',
      '/superadmin/solicitudes',
      Icons.fact_check_outlined,
      {UserRole.superadmin},
    ),
  ],
);
