// S3 · Monitoreo de la lavandería: cálculos sobre los pedidos que el panel ya
// lee (pedidosLavanderiaProvider). No hace consultas nuevas a Firestore.
import '../../../core/contrato/modelos/pedido.dart';

/// Un pedido a domicilio que el repartidor ya devolvió cuenta como entregado
/// aunque el estado del mostrador no se haya movido.
EstadoPedido estadoEfectivo(Pedido p) =>
    p.entregaCompletada ? EstadoPedido.entregado : p.estado;

bool esDelDia(Pedido p, DateTime dia) {
  final c = p.creadoEn;
  return c != null &&
      c.year == dia.year &&
      c.month == dia.month &&
      c.day == dia.day;
}

/// HU-38: cuántos pedidos de hoy hay en cada estado.
class ResumenDia {
  final Map<EstadoPedido, int> porEstado;
  final double montoTotal;
  const ResumenDia(this.porEstado, this.montoTotal);

  int get total => porEstado.values.fold(0, (a, b) => a + b);
  int de(EstadoPedido e) => porEstado[e] ?? 0;
}

ResumenDia resumenDelDia(List<Pedido> pedidos, {DateTime? hoy}) {
  final dia = hoy ?? DateTime.now();
  final cuenta = {for (final e in EstadoPedido.values) e: 0};
  var monto = 0.0;
  for (final p in pedidos) {
    if (!esDelDia(p, dia)) continue;
    final e = estadoEfectivo(p);
    cuenta[e] = cuenta[e]! + 1;
    monto += p.costoTotal;
  }
  return ResumenDia(cuenta, monto);
}

/// HU-39: un cliente de la lavandería con todos sus pedidos (más nuevo primero).
class ClienteConPedidos {
  final String clienteId;
  final String nombre;
  final List<Pedido> pedidos;
  const ClienteConPedidos(this.clienteId, this.nombre, this.pedidos);

  double get totalGastado => pedidos.fold(0, (a, p) => a + p.costoTotal);
  DateTime? get ultimoPedido => pedidos.first.creadoEn;
  int get activos =>
      pedidos.where((p) => estadoEfectivo(p) != EstadoPedido.entregado).length;
}

/// Agrupa por clienteId (si falta, por nombre). Ordena: el que pidió más
/// recientemente va primero.
List<ClienteConPedidos> clientesDeLavanderia(List<Pedido> pedidos) {
  final grupos = <String, List<Pedido>>{};
  for (final p in pedidos) {
    final clave = p.clienteId.isNotEmpty
        ? p.clienteId
        : 'nombre:${p.clienteNombre.trim().toLowerCase()}';
    grupos.putIfAbsent(clave, () => []).add(p);
  }
  final epoca = DateTime.fromMillisecondsSinceEpoch(0);
  final lista = <ClienteConPedidos>[];
  grupos.forEach((clave, ps) {
    ps.sort((a, b) => (b.creadoEn ?? epoca).compareTo(a.creadoEn ?? epoca));
    final nombre = ps
        .map((p) => p.clienteNombre.trim())
        .firstWhere((n) => n.isNotEmpty, orElse: () => 'Cliente sin nombre');
    lista.add(
      ClienteConPedidos(clave.startsWith('nombre:') ? '' : clave, nombre, ps),
    );
  });
  lista.sort(
    (a, b) => (b.ultimoPedido ?? epoca).compareTo(a.ultimoPedido ?? epoca),
  );
  return lista;
}
