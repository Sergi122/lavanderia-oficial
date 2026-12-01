import '../../../core/contrato/modelos/pedido.dart';

/// HU-66: a partir de cuántas horas un pedido sin entregar se avisa.
const horasAlertaPedido = 24;

/// El pedido lleva más de 24 h desde que se creó y todavía no se entregó.
bool pedidoAtrasado(Pedido p, {DateTime? ahora}) {
  final c = p.creadoEn;
  if (c == null || p.estado == EstadoPedido.entregado) return false;
  return (ahora ?? DateTime.now()).difference(c).inHours >= horasAlertaPedido;
}

/// Cuántos pedidos de la lista pasaron las 24 h sin entregarse.
int contarAtrasados(Iterable<Pedido> pedidos, {DateTime? ahora}) =>
    pedidos.where((p) => pedidoAtrasado(p, ahora: ahora)).length;

String dosDigitos(int n) => n.toString().padLeft(2, '0');

/// «05/11/2026 14:07».
String fechaHora(DateTime? d) => d == null
    ? 'sin fecha'
    : '${dosDigitos(d.day)}/${dosDigitos(d.month)}/${d.year} '
          '${dosDigitos(d.hour)}:${dosDigitos(d.minute)}';
