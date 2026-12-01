import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../../core/contrato/modelos/pedido.dart';
import '../../../core/theme/app_theme.dart';
import '../datos/monitoreo_pedidos.dart';

/// HU-38 · «Resumen del estado de los pedidos del día»: una tarjeta por estado
/// (recibido, en proceso, listo, entregado) más el total de hoy.
class ResumenPedidosDia extends StatelessWidget {
  final List<Pedido> pedidos;
  final VoidCallback? onVerClientes;
  const ResumenPedidosDia({
    super.key,
    required this.pedidos,
    this.onVerClientes,
  });

  static final colores = {
    EstadoPedido.recibido: Color(0xFF6C8CFF),
    EstadoPedido.enProceso: AppTheme.primary,
    EstadoPedido.listo: Color(0xFF1FA67A),
    EstadoPedido.entregado: Color(0xFF8B5CF6),
  };
  static const iconos = {
    EstadoPedido.recibido: Icons.inbox_outlined,
    EstadoPedido.enProceso: Icons.local_laundry_service_outlined,
    EstadoPedido.listo: Icons.check_circle_outline,
    EstadoPedido.entregado: Icons.task_alt,
  };
  static const titulos = {
    EstadoPedido.recibido: 'Recibidos',
    EstadoPedido.enProceso: 'En proceso',
    EstadoPedido.listo: 'Listos',
    EstadoPedido.entregado: 'Entregados',
  };

  @override
  Widget build(BuildContext context) {
    final r = resumenDelDia(pedidos);
    Widget tarjeta(String titulo, int valor, IconData icono, Color color) =>
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: color.withValues(alpha: 0.18)),
            boxShadow: [
              BoxShadow(color: color.withValues(alpha: 0.08), blurRadius: 12),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icono, size: 15, color: color),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      titulo,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: Colors.black54,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                '$valor',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  color: color,
                ),
              ),
            ],
          ),
        );

    final tarjetas = [
      for (final e in EstadoPedido.values)
        tarjeta(titulos[e]!, r.de(e), iconos[e]!, colores[e]!),
      tarjeta(
        'Total de hoy',
        r.total,
        Icons.receipt_long_outlined,
        AppTheme.tinta,
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'Resumen de pedidos de hoy',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
              ),
            ),
            if (onVerClientes != null)
              TextButton.icon(
                onPressed: onVerClientes,
                icon: const Icon(Icons.people_alt_outlined, size: 18),
                label: const Text('Clientes'),
              ),
          ],
        ),
        Text(
          r.total == 0
              ? 'Todavía no llegó ningún pedido hoy.'
              : 'Bs ${r.montoTotal.toStringAsFixed(2)} en pedidos creados hoy',
          style: const TextStyle(fontSize: 12, color: Colors.black54),
        ),
        const SizedBox(height: 10),
        LayoutBuilder(
          builder: (context, c) {
            final columnas = c.maxWidth >= 560 ? 5 : 3;
            final ancho = (c.maxWidth - 10 * (columnas - 1)) / columnas;
            return Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (var i = 0; i < tarjetas.length; i++)
                  SizedBox(width: ancho, child: tarjetas[i])
                      .animate()
                      .fadeIn(delay: (i * 60).ms)
                      .slideY(begin: 0.2, end: 0),
              ],
            );
          },
        ),
      ],
    );
  }
}
