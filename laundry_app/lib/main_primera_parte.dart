import 'package:go_router/go_router.dart';

import 'arranque.dart';
import 'core/arranque/modulo.dart';
import 'modulos/afiliacion/modulo_afiliacion.dart';
import 'modulos/cuentas/modulo_cuentas.dart';
import 'modulos/finanzas/modulo_finanzas.dart';
import 'modulos/lavanderia/modulo_lavanderia.dart';
import 'modulos/localizacion/modulo_localizacion.dart';
import 'modulos/pedidos_cliente/modulo_pedidos_cliente.dart';
import 'modulos/personal/modulo_personal.dart';

/// PRIMERA PARTE (los 5 módulos de octubre juntos), con el código nuevo:
/// S1 Cuentas y acceso (Luis) · S2 Pedidos del cliente (Sergio: localización
/// + pedidos) · S3 Gestión de lavanderías (Paulo: + abrir mi lavandería) ·
/// S4 Personal y empleo (Milen) · S5 Finanzas (Emanuel).
/// Lo demás (reparto, superadmin, IA de prendas) muestra
/// «Esta pantalla es de otro módulo».
final _abrirLavanderia = Modulo(
  numero: 3,
  id: 'abrir_lavanderia',
  nombre: 'Abrir mi lavandería',
  responsable: 'Paulo Ferrufino',
  rutas: moduloAfiliacion.rutas
      .where((r) => r is GoRoute && r.path == '/cliente/abrir-lavanderia')
      .toList(),
  entradas: moduloAfiliacion.entradas
      .where((e) => e.ruta == '/cliente/abrir-lavanderia')
      .toList(),
);

Future<void> main() => arrancarApp([
  moduloCuentas,
  moduloLocalizacion,
  moduloPedidosCliente,
  moduloLavanderia,
  _abrirLavanderia,
  moduloPersonal,
  moduloFinanzas,
]);
