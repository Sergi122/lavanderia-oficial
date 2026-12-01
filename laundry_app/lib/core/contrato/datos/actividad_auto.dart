import '../modelos/app_user.dart';
import '../modelos/lavanderia.dart';
import '../modelos/pedido.dart';

/// Actividades que cuentan como "trabajando" (máquinas del local + colgar).
const actividadesDeTrabajo = {
  'lavando',
  'secando',
  'planchando',
  'vapor',
  'colgando',
  'prensa',
};

/// Orden en que pasa la ropa por las máquinas y cuántos minutos se queda en
/// cada una (la última dura hasta que el pedido se marca listo).
const _ordenMaquinas = [
  ('lavando', 35),
  ('secando', 35),
  ('vapor', 15),
  ('planchando', 20),
  ('prensa', 0),
];

/// Cuándo y quién pasó el pedido a "en proceso" (el último que lo hizo).
CambioEstado? _inicioTrabajo(Pedido p) {
  for (final c in p.historialEstados.reversed) {
    if (c.estado == EstadoPedido.enProceso && c.porUid.isNotEmpty) return c;
  }
  return null;
}

String? quienLoTrabaja(Pedido p) => _inicioTrabajo(p)?.porUid;

/// Etapas de trabajo SOLO con las máquinas que tiene el local.
List<String> etapasDeTrabajo(List<String> maquinas) {
  final l = [
    for (final (m, _) in _ordenMaquinas)
      if (maquinas.contains(m)) m,
  ];
  return l.isEmpty ? Lavanderia.maquinasPorDefecto : l;
}

/// Etapa del pedido según los minutos desde que lo aceptó.
String etapaPorTiempo(List<String> maquinas, Duration desdeInicio) {
  final etapas = etapasDeTrabajo(maquinas);
  var min = desdeInicio.inMinutes;
  for (var i = 0; i < etapas.length; i++) {
    final dura = i == etapas.length - 1
        ? 0
        : _ordenMaquinas.firstWhere((o) => o.$1 == etapas[i]).$2;
    if (dura == 0 || min < dura) return etapas[i];
    min -= dura;
  }
  return etapas.last;
}

/// Qué está haciendo cada empleado, deducido de SUS pedidos (no reparte
/// tareas al azar):
/// - Si tiene un pedido "en proceso" que él empezó → trabajando en las
///   máquinas del local, en orden (lavadora, secadora, …, prensa) según el
///   tiempo desde que lo aceptó. Si después de aceptarlo eligió una máquina en
///   "Mi actividad", se respeta esa.
/// - Si no → descansando, hasta que acepte otro pedido.
/// Recibir ropa en el mostrador y entregarla al cliente/repartidor NO cambian
/// esto: son animaciones de un momento en la ciudad 3D y después vuelve aquí.
Map<String, String> actividadesAutomaticas(
  List<AppUser> equipo,
  List<Pedido> pedidos, {
  List<String> maquinas = Lavanderia.maquinasPorDefecto,
  DateTime? ahora,
}) {
  final now = ahora ?? DateTime.now();
  final validas = etapasDeTrabajo(maquinas).toSet();
  final inicioDe =
      <String, DateTime?>{}; // uid → inicio de su pedido más reciente
  var sinDueno = false; // pedidos viejos, de antes del historial de estados
  for (final p in pedidos.where((p) => p.estado == EstadoPedido.enProceso)) {
    final c = _inicioTrabajo(p);
    if (c == null) {
      sinDueno = true;
      continue;
    }
    final previo = inicioDe[c.porUid];
    if (!inicioDe.containsKey(c.porUid) ||
        (c.fecha != null && (previo == null || c.fecha!.isAfter(previo)))) {
      inicioDe[c.porUid] = c.fecha;
    }
  }

  String actividadDe(AppUser e) {
    if (inicioDe.containsKey(e.uid)) {
      final inicio = inicioDe[e.uid];
      final elegida =
          validas.contains(e.actividad) &&
          e.actividadEn != null &&
          inicio != null &&
          e.actividadEn!.isAfter(inicio.add(const Duration(minutes: 1)));
      if (elegida) return e.actividad;
      return etapaPorTiempo(
        maquinas,
        inicio == null ? Duration.zero : now.difference(inicio),
      );
    }
    if (sinDueno && actividadesDeTrabajo.contains(e.actividad)) {
      return validas.contains(e.actividad)
          ? e.actividad
          : etapasDeTrabajo(maquinas).last;
    }
    return 'descanso';
  }

  return {for (final e in equipo) e.uid: actividadDe(e)};
}
