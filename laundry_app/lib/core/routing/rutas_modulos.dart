import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../contrato/modelos/lavanderia.dart';
import '../contrato/modelos/pedido.dart';
import '../ubicacion/ubicacion.dart';

/// Puertas entre módulos: un módulo abre una pantalla de otro módulo por su
/// ruta (definida en core/router/app_router.dart), sin importar su código.
/// Así cada módulo se programa y se prueba por separado.

/// Prefijo del rol que está navegando (/cliente, /empleado, /admin...), para
/// que la ruta pase el control de acceso por rol del router.
String _prefijo(BuildContext context) {
  final seg = GoRouterState.of(context).uri.pathSegments;
  return seg.isEmpty ? 'cliente' : seg.first;
}

/// Procesamiento de pedidos (S10): registrar o identificar prendas con IA.
Future<T?> abrirRegistrarPrendas<T>(
  BuildContext context, {
  Pedido? pedido,
  Lavanderia? lavanderia,
}) => context.push<T>(
  '/${_prefijo(context)}/prendas',
  extra: (pedido: pedido, lavanderia: lavanderia),
);

/// Localización (S2): el cliente marca su casa en el mapa y vuelve con el punto.
Future<PuntoElegido?> abrirMarcarCasa(BuildContext context) =>
    context.push<PuntoElegido>('/cliente/marcar-casa');

/// Pedidos del cliente (S6): seguimiento de un pedido.
Future<void> abrirSeguimientoPedido(BuildContext context, String pedidoId) =>
    context.push('/cliente/seguimiento/$pedidoId');

/// Pedidos del cliente (S6): realizar un pedido nuevo.
Future<void> abrirRealizarPedido(BuildContext context) =>
    context.push('/cliente/realizar-pedido');

/// Personal y empleo (S4): el dueño abre «Empleados» (p. ej. desde Finanzas,
/// para definir salarios de la planilla).
void abrirGestionarEquipo(BuildContext context) =>
    context.go('/admin/empleados');
