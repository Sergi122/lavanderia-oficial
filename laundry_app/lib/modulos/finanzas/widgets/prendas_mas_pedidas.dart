import 'package:flutter/material.dart';

import '../../../core/contrato/modelos/pedido.dart';
import 'finanzas_widgets.dart';

// «Prendas más pedidas» SALIÓ de Finanzas (23-nov): no está en los casos de
// uso del módulo (RF-23 a RF-27). Se deja aquí, sin usar, para moverla al
// módulo que corresponda (p. ej. Gestión de lavandería o Procesamiento).

/// Las [cuantas] prendas con más unidades en los pedidos dados.
List<(String, double, IconData)> prendasMasPedidas(
  List<Pedido> pedidos, {
  int cuantas = 6,
}) {
  final total = <String, double>{};
  for (final p in pedidos) {
    p.prendas.forEach((k, v) => total[k] = (total[k] ?? 0) + v);
  }
  return (total.entries.toList()..sort((a, b) => b.value.compareTo(a.value)))
      .take(cuantas)
      .map((e) => (e.key, e.value, Icons.checkroom_outlined))
      .toList();
}

class BloquePrendasMasPedidas extends StatelessWidget {
  final List<Pedido> pedidos;
  const BloquePrendasMasPedidas({super.key, required this.pedidos});

  @override
  Widget build(BuildContext context) => BloqueFinanzas(
    titulo: 'Prendas más pedidas',
    subtitulo: 'Qué mueve tu lavandería',
    child: DesgloseGastos(
      filas: prendasMasPedidas(pedidos),
      dinero: false,
      vacio: 'Aún no hay prendas en pedidos cobrados.',
    ),
  );
}
