import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../sesion/auth_repository.dart';
import 'pedido_repository.dart';
import 'precio_pedido.dart';
import '../modelos/app_user.dart';
import '../modelos/lavanderia.dart';
import '../modelos/pedido.dart';

/// Actividad que se le asigna al empleado cuando avanza un pedido: al
/// aceptarlo empieza a trabajar. Marcarlo listo o entregarlo no la cambia
/// (la entrega es una animación de un momento en la ciudad 3D; si ya no le
/// quedan pedidos en proceso, el panel lo pasa solo a descanso).
String? actividadPorEstado(EstadoPedido nuevo) => switch (nuevo) {
  EstadoPedido.enProceso => 'lavando',
  _ => null,
};

Future<void> _actividad(WidgetRef ref, String? actividad) async {
  final u = ref.read(currentAppUserProvider).valueOrNull;
  if (actividad == null || u == null || u.role != UserRole.empleado) return;
  try {
    await ref.read(authRepositoryProvider).cambiarActividad(u.uid, actividad);
  } catch (_) {
    // la actividad es decorativa: si falla, el pedido igual avanzó
  }
}

/// Nombre que queda en el historial de estados (HU-19).
String _nombreDe(AppUser? u) {
  if (u == null) return '';
  final n = u.nombre.trim().isNotEmpty
      ? u.nombre.trim()
      : '${u.nombres} ${u.apellidos}'.trim();
  final rol = switch (u.role) {
    UserRole.empleado => 'empleado',
    UserRole.admin => 'admin',
    _ => u.role.name,
  };
  return n.isEmpty ? rol : '$n ($rol)';
}

/// Muestra en pantalla por qué no se pudo avanzar el pedido (por ejemplo,
/// otro empleado ya lo avanzó: [CambioEstadoInvalido]).
void avisarErrorPedido(BuildContext context, Object error) {
  if (!context.mounted) return;
  final texto = error is CambioEstadoInvalido
      ? error.toString()
      : 'No se pudo actualizar el pedido. Intenta de nuevo.';
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(texto)));
}

Future<void> avanzarPedido(WidgetRef ref, Pedido p, EstadoPedido nuevo) async {
  await ref
      .read(pedidoRepositoryProvider)
      .actualizarEstado(
        p.id,
        nuevo,
        costoPrendasConfirmado: await _precioDeLaLavanderia(ref, p, nuevo),
        porNombre: _nombreDe(ref.read(currentAppUserProvider).valueOrNull),
      );
  await _actividad(ref, actividadPorEstado(nuevo));
}

/// Al empezar a lavar, la lavandería recalcula el costo de las prendas con
/// SU lista de precios: el monto que mandó el celular del cliente se podía
/// manipular. Solo una vez por pedido.
Future<double?> _precioDeLaLavanderia(
  WidgetRef ref,
  Pedido p,
  EstadoPedido nuevo,
) async {
  if (p.precioConfirmado || nuevo != EstadoPedido.enProceso) return null;
  final doc = await ref
      .read(firestoreProvider)
      .collection('lavanderias')
      .doc(p.lavanderiaId)
      .get();
  if (!doc.exists) return null;
  final lav = Lavanderia.fromMap(doc.id, doc.data()!);
  return costoPrendasPara(
    lav,
    p.prendas,
    p.modoRopaRegular,
    p.cantidadRopaRegular,
  );
}

/// El cliente dejó su ropa en el mostrador: en la ciudad 3D se ve a quien la
/// registró recibiéndola y colgándola, y después vuelve a lo que estaba
/// haciendo (por eso aquí no se cambia su actividad).
Future<void> recibirRopa(WidgetRef ref, Pedido p) async {
  await ref.read(pedidoRepositoryProvider).marcarRopaRecibida(p.id);
}

/// Pedido de "yo llevo mis prendas" que todavía no llega al mostrador.
bool esperaRopaDelCliente(Pedido p) =>
    !p.necesitaRepartidor &&
    p.estado == EstadoPedido.recibido &&
    p.ropaRecibidaEn == null;

/// Se puede registrar la ropa cuando está en el mostrador y el precio
/// todavía no se confirmó (el cliente la trajo, o el repartidor ya la dejó).
bool puedeRegistrarPrendas(Pedido p) =>
    p.estado == EstadoPedido.recibido &&
    !p.precioConfirmado &&
    (!p.necesitaRepartidor || p.etapaReparto == EtapaReparto.enLavanderia);
