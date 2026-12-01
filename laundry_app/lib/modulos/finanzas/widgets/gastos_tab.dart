import 'package:flutter/material.dart';

import '../datos/calculos_finanzas.dart';
import 'finanzas_widgets.dart';

/// Pestaña «Gastos» (RF-24, RF-26.2): en qué se va el dinero y la lista de
/// gastos del período (al tocar uno con factura, se ve la factura).
class GastosTab extends StatelessWidget {
  final DatosFinanzas datos;
  final VoidCallback onAgregar;
  const GastosTab({super.key, required this.datos, required this.onAgregar});

  @override
  Widget build(BuildContext context) {
    final d = datos;
    final categorias = BloqueFinanzas(
      titulo: 'En qué se va el dinero',
      subtitulo: d.egresos > 0
          ? 'Total que salió: ${bs(d.egresos)}'
          : 'Egresos por categoría',
      child: DesgloseGastos(
        vacio: 'No hubo egresos en este período.',
        filas: [for (final f in d.porCategoria) (f.nombre, f.monto, f.icono)],
      ),
    );
    final movimientos = BloqueFinanzas(
      titulo: 'Movimientos',
      subtitulo: d.gastos.isEmpty
          ? 'Gastos registrados en el período'
          : '${d.gastos.length} gasto${d.gastos.length == 1 ? '' : 's'} · toca uno para ver su factura',
      child: d.gastos.isEmpty
          ? _Vacio(onAgregar: onAgregar)
          : ListaMovimientos(
              items: [
                for (final e in d.gastos)
                  Movimiento(
                    categoriaDe(e.descripcion),
                    [
                      detalleDe(e.descripcion),
                      if (e.facturaBase64.isNotEmpty) 'con factura',
                    ].where((s) => s.isNotEmpty).join(' · '),
                    -e.monto,
                    e.fecha,
                    adjuntoBase64: e.facturaBase64,
                  ),
              ],
            ),
    );
    final nota = d.planillaPeriodo > 0
        ? Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(
              'La planilla (${bs(d.planillaPeriodo)} en este período) se suma sola; '
              'el detalle está en la pestaña «Planilla».',
              style: const TextStyle(color: Colors.black54, fontSize: 13),
            ),
          )
        : const SizedBox.shrink();

    return LayoutBuilder(
      builder: (context, c) => ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: c.maxWidth >= 900
            ? [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: Column(children: [categorias, nota])),
                    const SizedBox(width: 14),
                    Expanded(child: movimientos),
                  ],
                ),
              ]
            : [categorias, nota, const SizedBox(height: 16), movimientos],
      ),
    );
  }
}

class _Vacio extends StatelessWidget {
  final VoidCallback onAgregar;
  const _Vacio({required this.onAgregar});

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Text(
        'Aún no registraste gastos en este período.',
        style: TextStyle(color: Colors.black54),
      ),
      const SizedBox(height: 10),
      SizedBox(
        height: 48,
        child: OutlinedButton.icon(
          onPressed: onAgregar,
          icon: const Icon(Icons.add_rounded),
          label: const Text('Agregar gasto'),
        ),
      ),
    ],
  );
}
