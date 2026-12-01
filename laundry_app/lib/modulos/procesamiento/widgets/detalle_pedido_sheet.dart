import 'package:flutter/material.dart';

import '../../../core/contrato/modelos/pedido.dart';
import '../../../core/theme/app_theme.dart';
import '../datos/alertas_pedido.dart';

/// Abre el detalle del pedido con su historial de estados (HU-19).
Future<void> mostrarDetallePedido(BuildContext context, Pedido pedido) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.6,
      maxChildSize: 0.92,
      builder: (_, scroll) => DetallePedido(pedido: pedido, scroll: scroll),
    ),
  );
}

class DetallePedido extends StatelessWidget {
  final Pedido pedido;
  final ScrollController? scroll;
  const DetallePedido({super.key, required this.pedido, this.scroll});

  @override
  Widget build(BuildContext context) {
    final p = pedido;
    final atrasado = pedidoAtrasado(p);
    return ListView(
      controller: scroll,
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
      children: [
        Text(
          'Pedido #${p.id.length >= 5 ? p.id.substring(0, 5).toUpperCase() : p.id}',
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 4),
        Text(
          [
            if (p.clienteNombre.isNotEmpty) p.clienteNombre,
            p.presencial ? 'Registrado en el mostrador' : p.tipoEntrega.label,
          ].join(' · '),
          style: const TextStyle(color: Colors.black54),
        ),
        const SizedBox(height: 4),
        Text(
          'Creado: ${fechaHora(p.creadoEn)}',
          style: const TextStyle(color: Colors.black54, fontSize: 13),
        ),
        if (atrasado) ...[const SizedBox(height: 10), const ChipAtrasado()],
        const SizedBox(height: 18),
        const Text(
          'Historial de estados',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        if (p.historialEstados.isEmpty)
          const Text(
            'Este pedido es anterior al historial: todavía no tiene cambios '
            'registrados.',
            style: TextStyle(color: Colors.black54, fontSize: 13),
          ),
        for (var i = 0; i < p.historialEstados.length; i++)
          _PasoHistorial(
            cambio: p.historialEstados[i],
            ultimo: i == p.historialEstados.length - 1,
          ),
      ],
    );
  }
}

class _PasoHistorial extends StatelessWidget {
  final CambioEstado cambio;
  final bool ultimo;
  const _PasoHistorial({required this.cambio, required this.ultimo});

  @override
  Widget build(BuildContext context) {
    final color = ultimo ? AppTheme.primary : Colors.black38;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 22,
            child: Column(
              children: [
                const SizedBox(height: 4),
                Icon(Icons.circle, size: 12, color: color),
                if (!ultimo)
                  Expanded(child: Container(width: 2, color: Colors.black12)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    cambio.estado.label,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: ultimo ? AppTheme.primary : Colors.black87,
                    ),
                  ),
                  Text(
                    '${fechaHora(cambio.fecha)} · '
                    '${cambio.porNombre.isNotEmpty ? cambio.porNombre : 'sin nombre'}',
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: Colors.black54,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Chip naranja de «más de 24 h» (HU-66).
class ChipAtrasado extends StatelessWidget {
  const ChipAtrasado({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: Colors.deepOrange.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.warning_amber_rounded, size: 14, color: Colors.deepOrange),
          SizedBox(width: 4),
          Text(
            'Más de 24 h',
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              color: Colors.deepOrange,
            ),
          ),
        ],
      ),
    );
  }
}
