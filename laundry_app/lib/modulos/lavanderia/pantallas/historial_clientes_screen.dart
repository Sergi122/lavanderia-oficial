import 'package:flutter/material.dart';

import '../../../core/marcos/marco_web.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/contrato/datos/pedido_repository.dart';
import '../../../core/contrato/modelos/pedido.dart';
import '../../../core/sesion/auth_repository.dart';
import '../../../core/theme/app_theme.dart';
import '../datos/monitoreo_pedidos.dart';
import '../widgets/resumen_dia.dart';

final _fecha = DateFormat('dd/MM/yyyy HH:mm');

String _codigo(Pedido p) =>
    '#${(p.id.length >= 5 ? p.id.substring(0, 5) : p.id).toUpperCase()}';

/// HU-39 · «Historial de pedidos de cada cliente de la lavandería»: lista de
/// clientes (agrupando los pedidos que el panel ya lee) y, al tocar uno, sus
/// pedidos con fecha, código, estado y total.
class HistorialClientesScreen extends ConsumerStatefulWidget {
  const HistorialClientesScreen({super.key});

  @override
  ConsumerState<HistorialClientesScreen> createState() =>
      _HistorialClientesScreenState();
}

class _HistorialClientesScreenState
    extends ConsumerState<HistorialClientesScreen> {
  String _filtro = '';

  @override
  Widget build(BuildContext context) {
    final lavanderiaId = ref
        .watch(currentAppUserProvider)
        .valueOrNull
        ?.lavanderiaId;
    return MarcoAdmin(
      ruta: '/admin/clientes',
      titulo: 'Clientes',
      subtitulo: 'Quién te compra y qué opinan',
      child: lavanderiaId == null
          ? const Center(child: Text('No tienes una lavandería asignada.'))
          : ref
                .watch(pedidosLavanderiaProvider(lavanderiaId))
                .when(
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (e, _) =>
                      Center(child: Text('Error al cargar pedidos: $e')),
                  data: (pedidos) {
                    final todos = clientesDeLavanderia(pedidos);
                    final q = _filtro.trim().toLowerCase();
                    final clientes = q.isEmpty
                        ? todos
                        : todos
                              .where((c) => c.nombre.toLowerCase().contains(q))
                              .toList();
                    return ListView(
                      padding: const EdgeInsets.all(20),
                      children: [
                        TextField(
                          onChanged: (v) => setState(() => _filtro = v),
                          decoration: const InputDecoration(
                            prefixIcon: Icon(Icons.search),
                            hintText: 'Buscar cliente por nombre…',
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '${todos.length} cliente(s) · ${pedidos.length} pedido(s) en total',
                          style: const TextStyle(
                            fontSize: 12,
                            color: Colors.black54,
                          ),
                        ),
                        const SizedBox(height: 12),
                        if (clientes.isEmpty)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 24),
                            child: Text(
                              'Todavía no hay clientes con pedidos.',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: Colors.black54),
                            ),
                          ),
                        for (final c in clientes)
                          Card(
                            margin: const EdgeInsets.only(bottom: 10),
                            child: ListTile(
                              leading: CircleAvatar(
                                backgroundColor: AppTheme.primary.withValues(
                                  alpha: 0.12,
                                ),
                                child: Text(
                                  c.nombre[0].toUpperCase(),
                                  style: TextStyle(
                                    color: AppTheme.primary,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              title: Text(
                                c.nombre,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              subtitle: Text(
                                '${c.pedidos.length} pedido(s)'
                                '${c.activos > 0 ? ' · ${c.activos} en curso' : ''}'
                                '${c.ultimoPedido != null ? '\nÚltimo: ${_fecha.format(c.ultimoPedido!)}' : ''}',
                              ),
                              isThreeLine: c.ultimoPedido != null,
                              trailing: Text(
                                'Bs ${c.totalGastado.toStringAsFixed(2)}',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.primary,
                                ),
                              ),
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => PedidosDeClienteScreen(
                                    lavanderiaId: lavanderiaId,
                                    clienteId: c.clienteId,
                                    nombre: c.nombre,
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
    );
  }
}

/// Pedidos de un cliente en esta lavandería (se recalcula en vivo con el mismo
/// stream del panel).
class PedidosDeClienteScreen extends ConsumerWidget {
  final String lavanderiaId;
  final String clienteId;
  final String nombre;
  const PedidosDeClienteScreen({
    super.key,
    required this.lavanderiaId,
    required this.clienteId,
    required this.nombre,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(title: Text(nombre)),
      body: ref
          .watch(pedidosLavanderiaProvider(lavanderiaId))
          .when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Center(child: Text('Error al cargar pedidos: $e')),
            data: (pedidos) {
              final grupo = clientesDeLavanderia(pedidos).where(
                (c) => clienteId.isNotEmpty
                    ? c.clienteId == clienteId
                    : c.clienteId.isEmpty && c.nombre == nombre,
              );
              if (grupo.isEmpty) {
                return const Center(
                  child: Text('Este cliente ya no tiene pedidos.'),
                );
              }
              final c = grupo.first;
              return ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  Text(
                    '${c.pedidos.length} pedido(s) · Bs ${c.totalGastado.toStringAsFixed(2)} en total',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 12),
                  for (final p in c.pedidos) _FilaPedido(pedido: p),
                ],
              );
            },
          ),
    );
  }
}

class _FilaPedido extends StatelessWidget {
  final Pedido pedido;
  const _FilaPedido({required this.pedido});

  @override
  Widget build(BuildContext context) {
    final estado = estadoEfectivo(pedido);
    final color = ResumenPedidosDia.colores[estado]!;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        leading: Icon(ResumenPedidosDia.iconos[estado], color: color),
        title: Text(
          _codigo(pedido),
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Text(
          '${pedido.creadoEn == null ? 'Sin fecha' : _fecha.format(pedido.creadoEn!)}'
          ' · ${pedido.totalPrendas} prenda(s)',
        ),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              'Bs ${pedido.costoTotal.toStringAsFixed(2)}',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                estado.label,
                style: TextStyle(
                  fontSize: 11,
                  color: color,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
