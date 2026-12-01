import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/sesion/auth_repository.dart';
import '../../../core/contrato/modelos/pedido.dart';
import '../../../core/widgets/dashboard_widgets.dart';
import '../../../core/widgets/ui_mock.dart';
import '../datos/repartidor_repository.dart';
import 'entregas_en_curso.dart';
import 'ruta_encargo_screen.dart';

class RepartidorHomeScreen extends ConsumerWidget {
  const RepartidorHomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final historial =
        ref.watch(historialEntregasProvider).valueOrNull ?? const [];
    // ¡Nuevo encargo!: aviso grande al aparecer un pedido disponible.
    final yo = ref.watch(currentAppUserProvider).valueOrNull;
    final disponible = yo?.disponibleEncargos ?? true;
    ref.listen(pedidosDisponiblesProvider, (antes, ahora) {
      if (!(ref.read(currentAppUserProvider).valueOrNull?.disponibleEncargos ??
          true)) {
        return;
      }
      final previos = antes?.valueOrNull?.map((p) => p.id).toSet();
      final lista = ahora.valueOrNull;
      if (previos == null || lista == null) return;
      final uid = ref.read(firebaseAuthProvider).currentUser?.uid;
      final nuevos = lista
          .where((p) => !previos.contains(p.id) && p.clienteId != uid)
          .toList();
      if (nuevos.isEmpty || !context.mounted) return;
      _avisarNuevo(context, ref, nuevos.first);
    });
    final hace7 = DateTime.now().subtract(const Duration(days: 7));
    final semana = historial.where(
      (p) => p.creadoEn == null || p.creadoEn!.isAfter(hace7),
    );
    final ganancias = semana.fold(0.0, (a, p) => a + p.costoEnvio);
    final nombre = (yo?.nombre ?? '').split(' ').first;

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        bottomNavigationBar: NavMock(
          actual: 0,
          items: const [
            (icono: Icons.local_shipping_outlined, texto: 'Encargos'),
            (icono: Icons.water_drop_outlined, texto: 'Pedir lavado'),
            (icono: Icons.inventory_2_outlined, texto: 'Mis pedidos'),
            (icono: Icons.person_outline_rounded, texto: 'Perfil'),
          ],
          onElegir: (i) {
            switch (i) {
              case 1:
                context.push('/cliente/realizar-pedido');
              case 2:
                context.push('/cliente');
              case 3:
                context.push('/repartidor/perfil');
            }
          },
        ),
        body: Column(
          children: [
            EncabezadoMock(
              titulo: nombre.isEmpty ? 'Hola' : 'Hola, $nombre',
              subtitulo: Row(
                children: [
                  Container(
                    width: 7,
                    height: 7,
                    decoration: BoxDecoration(
                      color: disponible ? Mock.exito : Mock.grisClaro,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    disponible ? 'Disponible para encargos' : 'No disponible',
                    style: TextStyle(
                      color: disponible ? Mock.exito : Mock.gris,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              acciones: [
                Switch(
                  value: disponible,
                  onChanged: yo == null
                      ? null
                      : (v) => ref
                            .read(firestoreProvider)
                            .collection('usuarios')
                            .doc(yo.uid)
                            .update({'disponibleEncargos': v}),
                ),
                BotonCirculo(
                  icono: Icons.logout_rounded,
                  tam: 44,
                  tooltip: 'Cerrar sesión',
                  onTap: () => ref.read(authRepositoryProvider).cerrarSesion(),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
              child: Row(
                children: [
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [Mock.azul, Mock.verde],
                        ),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Bs ${ganancias.toStringAsFixed(0)}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 24,
                            ),
                          ),
                          const Text(
                            'Ganado esta semana',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 12.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TarjetaMock(
                      padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${historial.length}',
                            style: const TextStyle(
                              color: Mock.tinta,
                              fontWeight: FontWeight.w800,
                              fontSize: 24,
                            ),
                          ),
                          const Text('Entregas', style: Mock.sub),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 14, 20, 0),
              child: _ChipsPestanas(
                opciones: ['Disponibles', 'En curso', 'Historial'],
              ),
            ),
            const Expanded(
              child: TabBarView(
                children: [
                  _TabDisponibles(),
                  TabEntregasEnCurso(),
                  _TabHistorial(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Chips del mockup conectados al TabController de la pantalla.
class _ChipsPestanas extends StatelessWidget {
  final List<String> opciones;
  const _ChipsPestanas({required this.opciones});

  @override
  Widget build(BuildContext context) {
    final c = DefaultTabController.of(context);
    return AnimatedBuilder(
      animation: c,
      builder: (context, _) => Align(
        alignment: Alignment.centerLeft,
        child: ChipsMock(
          opciones: opciones,
          elegido: c.index,
          onElegir: c.animateTo,
        ),
      ),
    );
  }
}

Future<void> _aceptarEncargo(
  BuildContext context,
  WidgetRef ref,
  Pedido pedido,
) async {
  try {
    final yo = ref.read(currentAppUserProvider).valueOrNull;
    await ref
        .read(repartidorRepositoryProvider)
        .aceptarPedido(
          pedido.id,
          nombre: yo?.nombre ?? '',
          telefono: yo?.telefono ?? '',
        );
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('¡Encargo aceptado! Revísalo en "En curso".'),
        ),
      );
    }
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Alguien más ya tomó este encargo.')),
      );
    }
  }
}

void _avisarNuevo(BuildContext context, WidgetRef ref, Pedido p) {
  showModalBottomSheet(
    context: context,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
    ),
    builder: (c) => Padding(
      padding: const EdgeInsets.fromLTRB(22, 18, 22, 26),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppTheme.primary.withValues(alpha: 0.12),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.two_wheeler,
                      color: AppTheme.primary,
                    ),
                  )
                  .animate(onPlay: (a) => a.repeat(reverse: true))
                  .scale(
                    begin: const Offset(1, 1),
                    end: const Offset(1.12, 1.12),
                  ),
              const SizedBox(width: 12),
              const Expanded(
                child: Text(
                  '¡Nuevo encargo cerca!',
                  style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            '${p.lavanderiaNombre} · ${p.totalPrendas} prendas · '
            'pagan Bs ${p.costoEnvio.toStringAsFixed(0)}',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          _DatosEncargo(p: p),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.pop(c),
                  child: const Text('Después'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton.icon(
                  onPressed: () async {
                    Navigator.pop(c);
                    final acepto = await Navigator.push<bool>(
                      context,
                      MaterialPageRoute(
                        builder: (_) => RutaEncargoScreen(pedido: p),
                      ),
                    );
                    if (acepto == true && context.mounted) {
                      await _aceptarEncargo(context, ref, p);
                    }
                  },
                  icon: const Icon(Icons.map_outlined),
                  label: const Text('Ver en el mapa'),
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

/// Datos del encargo que el repartidor necesita para decidir: dónde, cuánta
/// ropa y cuánto pagan.
class _DatosEncargo extends StatelessWidget {
  final Pedido p;
  const _DatosEncargo({required this.p});

  @override
  Widget build(BuildContext context) {
    Widget fila(IconData i, String t) => Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(i, size: 17, color: AppTheme.primary),
          const SizedBox(width: 8),
          Expanded(child: Text(t, style: const TextStyle(fontSize: 13))),
        ],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        fila(
          Icons.home_outlined,
          p.direccionRecojo.isEmpty
              ? 'Sin dirección escrita'
              : p.direccionRecojo,
        ),
        fila(
          Icons.checkroom_outlined,
          '${p.totalPrendas} prendas · ${resumenCarga(p.prendas, p.resumenRopaRegular)}',
        ),
        if (p.notas.isNotEmpty) fila(Icons.sticky_note_2_outlined, p.notas),
      ],
    );
  }
}

class _TabDisponibles extends ConsumerWidget {
  const _TabDisponibles();

  Future<void> _verRuta(
    BuildContext context,
    WidgetRef ref,
    Pedido pedido,
  ) async {
    final acepto = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => RutaEncargoScreen(pedido: pedido)),
    );
    if (acepto == true && context.mounted)
      await _aceptarEncargo(context, ref, pedido);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final uid = ref.watch(firebaseAuthProvider).currentUser?.uid;
    final pedidosAsync = ref.watch(pedidosDisponiblesProvider);

    return pedidosAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('Error al cargar encargos: $e')),
      data: (todos) {
        // un repartidor no puede tomar su propio pedido
        final pedidos = todos.where((p) => p.clienteId != uid).toList();
        final disponible =
            ref.watch(currentAppUserProvider).valueOrNull?.disponibleEncargos ??
            true;
        if (!disponible) {
          return const EstadoVacio(
            icono: Icons.pause_circle_outline,
            mensaje: 'Estás como "No disponible". Actívalo arriba para ver encargos.',
          );
        }
        if (pedidos.isEmpty) {
          return const EstadoVacio(
            icono: Icons.inbox_outlined,
            mensaje: 'No hay encargos disponibles por ahora.',
          );
        }
        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          children: [
            for (var i = 0; i < pedidos.length; i++)
              Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: i == 0
                        ? _EncargoDestacado(
                            p: pedidos[i],
                            onVer: () => _verRuta(context, ref, pedidos[i]),
                            onAceptar: () =>
                                _aceptarEncargo(context, ref, pedidos[i]),
                          )
                        : _EncargoFila(
                            p: pedidos[i],
                            onTap: () => _verRuta(context, ref, pedidos[i]),
                          ),
                  )
                  .animate()
                  .fadeIn(delay: (i * 70).ms, duration: 350.ms)
                  .slideY(begin: 0.08, end: 0, curve: Curves.easeOutCubic),
          ],
        );
      },
    );
  }
}

String _haceCuanto(DateTime? d) {
  if (d == null) return '';
  final m = DateTime.now().difference(d).inMinutes;
  if (m < 60) return 'Hace ${m < 1 ? 1 : m} min';
  return 'Hace ${m ~/ 60} h';
}

/// El encargo más nuevo, grande y con botones (WF-09 «¡Nuevo encargo cerca!»).
class _EncargoDestacado extends StatelessWidget {
  final Pedido p;
  final VoidCallback onVer;
  final VoidCallback onAceptar;
  const _EncargoDestacado({
    required this.p,
    required this.onVer,
    required this.onAceptar,
  });

  @override
  Widget build(BuildContext context) {
    Widget fila(IconData i, String t) => Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        children: [
          Icon(i, size: 18, color: Mock.gris),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              t,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 13.5, color: Mock.tinta),
            ),
          ),
        ],
      ),
    );
    return TarjetaMock(
      resaltada: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const IconoCaja(
                Icons.notifications_none_rounded,
                lleno: true,
                tam: 40,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '¡Nuevo encargo cerca!',
                      style: Mock.fuerte.copyWith(fontSize: 16.5),
                    ),
                    Text(
                      [
                        _haceCuanto(p.creadoEn),
                        codigoDePedido(p.id),
                      ].where((x) => x.isNotEmpty).join(' · '),
                      style: Mock.sub,
                    ),
                  ],
                ),
              ),
              Text(
                'Bs ${p.costoEnvio.toStringAsFixed(0)}',
                style: const TextStyle(
                  color: Mock.verde,
                  fontWeight: FontWeight.w800,
                  fontSize: 17,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          fila(
            Icons.location_on_outlined,
            p.direccionRecojo.isEmpty
                ? 'Recoger: sin dirección escrita'
                : 'Recoger en ${p.direccionRecojo}',
          ),
          fila(Icons.storefront_outlined, 'Llevar a ${p.lavanderiaNombre}'),
          fila(
            Icons.checkroom_outlined,
            '${p.totalPrendas} prendas · ${resumenCarga(p.prendas, p.resumenRopaRegular)}',
          ),
          if (p.sinRepartidorPreocupante)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                'Espera hace ${p.minutosSinRepartidor} min: ¡el cliente necesita a alguien!',
                style: const TextStyle(
                  color: Mock.naranja,
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              ),
            ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onVer,
                  icon: const Icon(Icons.near_me_outlined),
                  label: const Text('Ver recorrido'),
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: Mock.azul),
                    padding: const EdgeInsets.symmetric(vertical: 13),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.icon(
                  onPressed: onAceptar,
                  icon: const Icon(Icons.check_rounded),
                  label: const Text('Aceptar'),
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 13),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Los demás encargos, en una fila compacta (toca para ver el recorrido).
class _EncargoFila extends StatelessWidget {
  final Pedido p;
  final VoidCallback onTap;
  const _EncargoFila({required this.p, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return TarjetaMock(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          const IconoCaja(Icons.inventory_2_outlined, tam: 40),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${codigoDePedido(p.id)} · ${p.direccionRecojo.isEmpty ? p.lavanderiaNombre : p.direccionRecojo}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Mock.fuerte,
                ),
                Text(
                  '${p.totalPrendas} prendas · recojo a domicilio',
                  style: Mock.sub,
                ),
              ],
            ),
          ),
          Text(
            'Bs ${p.costoEnvio.toStringAsFixed(0)}',
            style: const TextStyle(
              color: Mock.verde,
              fontWeight: FontWeight.w800,
              fontSize: 15,
            ),
          ),
        ],
      ),
    );
  }
}

class _TabHistorial extends ConsumerWidget {
  const _TabHistorial();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pedidosAsync = ref.watch(historialEntregasProvider);

    return pedidosAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('Error al cargar tu historial: $e')),
      data: (pedidos) {
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const SizedBox(height: 16),
            if (pedidos.isEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 24),
                child: EstadoVacio(
                  icono: Icons.history,
                  mensaje: 'Todavía no completaste ninguna entrega.',
                ),
              )
            else
              for (final p in pedidos)
                Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: ListTile(
                    title: Text(p.lavanderiaNombre),
                    subtitle: Text(p.direccionRecojo),
                    trailing: Text(
                      '+Bs ${p.costoEnvio.toStringAsFixed(0)}',
                      style: const TextStyle(
                        color: Colors.green,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
          ],
        );
      },
    );
  }
}
