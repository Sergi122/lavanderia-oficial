import 'package:flutter/material.dart';

import '../routing/rutas_modulos.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../theme/app_theme.dart';
import '../contrato/datos/pedido_acciones.dart';
import '../contrato/modelos/pedido.dart';

class OrdenCard extends ConsumerWidget {
  final Pedido pedido;
  final VoidCallback? onDetalle;
  const OrdenCard({super.key, required this.pedido, this.onDetalle});

  EstadoPedido? get _siguienteEstado {
    switch (pedido.estado) {
      case EstadoPedido.recibido:
        return EstadoPedido.enProceso;
      case EstadoPedido.enProceso:
        return EstadoPedido.listo;
      case EstadoPedido.listo:
        return EstadoPedido.entregado;
      case EstadoPedido.entregado:
        return null;
    }
  }

  Color _colorEstado(EstadoPedido estado) {
    switch (estado) {
      case EstadoPedido.recibido:
        return AppTheme.secondary;
      case EstadoPedido.enProceso:
        return AppTheme.primary;
      case EstadoPedido.listo:
        return Colors.green;
      case EstadoPedido.entregado:
        return Colors.grey;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Con recojo a domicilio: no se empieza a lavar hasta que la ropa llegó, y
    // la entrega final la cierra el repartidor (con foto), no el empleado.
    var siguiente = _siguienteEstado;
    String? bloqueo;
    if (pedido.necesitaRepartidor) {
      if (pedido.estado == EstadoPedido.recibido &&
          !pedido.ropaLlegoALavanderia) {
        siguiente = null;
        bloqueo = 'Esperando que el repartidor traiga la ropa';
      } else if (pedido.estado == EstadoPedido.listo) {
        siguiente = null;
        bloqueo = 'Listo: el repartidor la llevará al cliente';
      }
    }
    final esperaCliente = esperaRopaDelCliente(pedido);
    if (esperaCliente) siguiente = null;
    final (estadoTxt, color) = pedido.estado == EstadoPedido.recibido
        ? (pedido.ropaRecibida
              ? ('En cola', AppTheme.secondary)
              : ('Pendiente', const Color(0xFFF59E0B)))
        : (
            switch (pedido.estado) {
              EstadoPedido.enProceso => 'Lavando',
              EstadoPedido.listo => 'Listo',
              _ => pedido.estado.label,
            },
            _colorEstado(pedido.estado),
          );
    final entrega = pedido.tipoEntrega == TipoEntrega.recojoDomicilio
        ? 'Recojo a domicilio'
        : 'Lo trae el cliente';
    final carga = pedido.resumenRopaRegular.isEmpty
        ? '${pedido.totalPrendas} prendas'
        : pedido.totalPrendas == 0
        ? pedido.resumenRopaRegular
        : '${pedido.totalPrendas} prendas + ${pedido.resumenRopaRegular}';

    final registrar = puedeRegistrarPrendas(pedido);
    final textoSiguiente = switch (siguiente) {
      EstadoPedido.enProceso => 'Empezar lavado',
      EstadoPedido.listo => 'Marcar lista',
      EstadoPedido.entregado => 'Entregar',
      _ => '',
    };
    final Widget? principal = registrar
        ? FilledButton.icon(
            onPressed: () => abrirRegistrarPrendas(context, pedido: pedido),
            icon: const Icon(Icons.check_rounded),
            label: Text(
              esperaCliente
                  ? 'Recibí la ropa del cliente'
                  : 'Registrar prendas',
            ),
          )
        : siguiente != null
        ? FilledButton.icon(
            onPressed: () => avanzarPedido(
              ref,
              pedido,
              siguiente!,
            ).catchError((Object e) => avisarErrorPedido(context, e)),
            icon: const Icon(Icons.check_rounded),
            label: Text(textoSiguiente),
          )
        : null;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFDCE6F2)),
      ),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${codigoDePedido(pedido.id)} · ${pedido.clienteNombre}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 15.5,
                        color: AppTheme.tinta,
                      ),
                    ),
                    Text(
                      '$entrega · $carga · Bs ${pedido.costoTotal.toStringAsFixed(0)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFF5B6B80),
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.13),
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: color,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      estadoTxt,
                      style: TextStyle(
                        color: color,
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (pedido.necesitaRepartidor) ...[
            const SizedBox(height: 6),
            Text(
              pedido.repartidorUid == null
                  ? (pedido.sinRepartidorPreocupante
                        ? 'Sin repartidor hace ${pedido.minutosSinRepartidor} min'
                        : 'Buscando repartidor…')
                  : pedido.entregaCompletada
                  ? 'Repartidor: entrega completada'
                  : 'Repartidor: ${pedido.etapaReparto.label}',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: pedido.repartidorUid == null
                    ? (pedido.sinRepartidorPreocupante
                          ? Colors.red
                          : const Color(0xFFF59E0B))
                    : const Color(0xFF1F9D57),
              ),
            ),
          ],
          if (pedido.notas.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              'Notas: ${pedido.notas}',
              style: const TextStyle(fontSize: 12, color: Color(0xFF5B6B80)),
            ),
          ],
          if (bloqueo != null) ...[
            const SizedBox(height: 4),
            Text(
              bloqueo,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Color(0xFF5B6B80),
              ),
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                flex: 2,
                child: OutlinedButton(
                  onPressed: onDetalle,
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: AppTheme.primary),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  child: const Text('Detalle'),
                ),
              ),
              if (principal != null) ...[
                const SizedBox(width: 10),
                Expanded(flex: 3, child: principal),
              ],
            ],
          ),
          if (esperaCliente)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => recibirRopa(ref, pedido),
                child: const Text('Solo marcar como recibida'),
              ),
            ),
        ],
      ),
    );
  }
}
