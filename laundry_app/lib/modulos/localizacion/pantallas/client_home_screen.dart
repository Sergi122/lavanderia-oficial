import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/arranque/modulo.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/sesion/auth_repository.dart';
import '../../../core/contrato/modelos/app_user.dart';
import '../../../core/widgets/ui_mock.dart';
import '../../../core/contrato/datos/pedido_repository.dart';
import '../../../core/contrato/modelos/pedido.dart';
import 'mapa_lavanderias_screen.dart';
import '../../../core/marcos/navegacion_cliente.dart';
import '../../../core/routing/rutas_modulos.dart';

/// Inicio del cliente (S2 · Localización): el mapa con su ubicación, su casa y
/// las lavanderías. Pedidos, soporte y perfil están en la barra de abajo (no se
/// repiten aquí); «Realizar pedido» es la puerta al módulo S6 y solo sale si
/// ese módulo está en la app.
class ClientHomeScreen extends ConsumerWidget {
  const ClientHomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appUser = ref.watch(currentAppUserProvider).valueOrNull;
    final rutas = ref.watch(rutasActivasProvider);

    final rol = appUser?.role ?? UserRole.cliente;
    final panelPropio = switch (rol) {
      UserRole.empleado => '/empleado',
      UserRole.repartidor => '/repartidor',
      _ => null,
    };
    final esCliente = panelPropio == null;
    final perfilCompleto = appUser?.perfilCompleto ?? true;
    final nombre = (appUser?.nombres.isNotEmpty ?? false)
        ? appUser!.nombres.split(' ').first
        : (appUser?.nombre.split(' ').first ?? '');
    final zona = (appUser?.direccion ?? '').trim();
    final pedidos = rutas.tiene('/cliente/pedidos')
        ? (ref.watch(misPedidosProvider).valueOrNull ?? const <Pedido>[])
        : const <Pedido>[];
    final activo = pedidos
        .where((p) => p.estado != EstadoPedido.entregado)
        .firstOrNull;

    return Scaffold(
      bottomNavigationBar: esCliente
          ? const NavegacionCliente(actual: 0)
          : null,
      body: Column(
        children: [
          EncabezadoMock(
            titulo: nombre.isEmpty ? 'Hola' : 'Hola, $nombre',
            subtitulo: Text(
              zona.isEmpty ? 'La Paz' : zona,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            acciones: [
              if (rutas.tiene('/cliente/notificaciones'))
                BotonCirculo(
                  icono: Icons.notifications_none_rounded,
                  tam: 44,
                  tooltip: 'Notificaciones',
                  onTap: () => context.push('/cliente/notificaciones'),
                ),
              if (panelPropio != null)
                BotonCirculo(
                  icono: Icons.swap_horiz_rounded,
                  tam: 44,
                  tooltip: 'Volver a mi panel de trabajo',
                  onTap: () => context.go(panelPropio),
                ),
              if (!esCliente || !rutas.tiene('/cliente/perfil'))
                BotonCirculo(
                  icono: Icons.logout_rounded,
                  tam: 44,
                  tooltip: 'Cerrar sesión',
                  onTap: () => ref.read(authRepositoryProvider).cerrarSesion(),
                ),
            ],
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
              children: [
                if (rutas.tiene('/cliente/realizar-pedido')) ...[
                  _TocaLavar(onTap: () => abrirRealizarPedido(context)),
                  const SizedBox(height: 18),
                ],
                if (esCliente &&
                    !perfilCompleto &&
                    rutas.tiene('/cliente/completar-perfil')) ...[
                  _FilaTarjeta(
                    icono: Icons.assignment_ind_outlined,
                    color: Mock.naranja,
                    titulo: 'Completa tu perfil',
                    detalle: 'Faltan tus datos para pedir más rápido',
                    onTap: () => context.push('/cliente/completar-perfil'),
                  ),
                  const SizedBox(height: 14),
                ],
                SeccionMock(
                  'Lavanderías cerca de ti',
                  enlace: 'Ver todas',
                  onEnlace: () => context.push('/cliente/mapa'),
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: const MapaLavanderiasScreen(embebido: true, alto: 220),
                ),
                const SizedBox(height: 8),
                const _Leyenda(),
                // RF-10 Marcar casa en el mapa: el cliente la abre directo
                // desde su inicio (un toque), sin pasar por otro menú.
                if (esCliente && rutas.tiene('/cliente/marcar-casa')) ...[
                  const SizedBox(height: 14),
                  _FilaTarjeta(
                    icono: Icons.home_rounded,
                    color: Colors.deepOrange,
                    titulo: appUser?.ubicacionLat != null
                        ? 'Mi casa · Cambiar'
                        : 'Marcar mi casa',
                    detalle: appUser?.ubicacionLat != null
                        ? ((appUser?.direccion ?? '').trim().isEmpty
                              ? 'Marcada en el mapa'
                              : appUser!.direccion.trim())
                        : 'Ubícala en el mapa para tus recojos',
                    onTap: () async {
                      final r = await abrirMarcarCasa(context);
                      if (r != null && context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Ubicación de tu casa guardada'),
                          ),
                        );
                      }
                    },
                  ),
                ],
                if (activo != null) ...[
                  const SizedBox(height: 14),
                  _PedidoActivo(
                    pedido: activo,
                    onTap: () => abrirSeguimientoPedido(context, activo.id),
                  ),
                ],
                if (esCliente && rutas.tiene('/cliente/asistencia')) ...[
                  const SizedBox(height: 14),
                  _FilaTarjeta(
                    icono: Icons.headset_mic_outlined,
                    color: Mock.naranja,
                    titulo: 'Ticket de asistencia',
                    detalle: '¿Pasó algo con tu pedido?',
                    onTap: () => context.push('/cliente/asistencia'),
                  ),
                ],
                // Empleado y repartidor no tienen barra de abajo: sus pedidos
                // de lavado se abren desde aquí.
                if (!esCliente && rutas.tiene('/cliente/pedidos')) ...[
                  const SizedBox(height: 14),
                  _FilaTarjeta(
                    icono: Icons.inventory_2_outlined,
                    color: Mock.azul,
                    titulo: 'Mis pedidos',
                    detalle: 'Sigue y califica tus pedidos',
                    onTap: () => context.push('/cliente/pedidos'),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Tarjeta azul-verde «¿Toca lavar?» con el botón blanco de pedir.
class _TocaLavar extends StatelessWidget {
  final VoidCallback onTap;
  const _TocaLavar({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [AppTheme.primary, AppTheme.secondary],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '¿Toca lavar?',
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w800,
              fontSize: 21,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Te recogemos la ropa en casa y te avisamos en cada paso.',
            style: TextStyle(color: Colors.white, fontSize: 13.5, height: 1.35),
          ),
          const SizedBox(height: 14),
          Material(
            color: Colors.white,
            shape: const StadiumBorder(),
            child: InkWell(
              customBorder: const StadiumBorder(),
              onTap: onTap,
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 22, vertical: 13),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.add_rounded, color: AppTheme.primary),
                    SizedBox(width: 8),
                    Text(
                      'Realizar pedido',
                      style: TextStyle(
                        color: AppTheme.primary,
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Tarjeta del pedido en curso con su barra de avance.
class _PedidoActivo extends StatelessWidget {
  final Pedido pedido;
  final VoidCallback onTap;
  const _PedidoActivo({required this.pedido, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final avance = switch (pedido.estado) {
      EstadoPedido.recibido => 0.25,
      EstadoPedido.enProceso => 0.55,
      EstadoPedido.listo => 0.85,
      EstadoPedido.entregado => 1.0,
    };
    final codigo = codigoDePedido(pedido.id);
    final entrega = pedido.necesitaRepartidor
        ? 'Recojo a domicilio'
        : 'Lo llevo yo';
    return TarjetaMock(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$codigo · ${pedido.lavanderiaNombre}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Mock.fuerte.copyWith(fontSize: 16),
                    ),
                    Text(entrega, style: Mock.sub),
                  ],
                ),
              ),
              PildoraEstado(pedido.estado.label),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: avance,
              minHeight: 8,
              backgroundColor: Mock.azulSuave,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Total Bs ${pedido.costoTotal.toStringAsFixed(2)}',
                  style: Mock.sub,
                ),
              ),
              Text(
                'Seguir mi pedido →',
                style: TextStyle(
                  color: Mock.azul,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Fila blanca con ícono de color, título, detalle y «›».
class _FilaTarjeta extends StatelessWidget {
  final IconData icono;
  final Color color;
  final String titulo;
  final String detalle;
  final VoidCallback onTap;
  const _FilaTarjeta({
    required this.icono,
    required this.color,
    required this.titulo,
    required this.detalle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return TarjetaMock(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          IconoCaja(icono, color: color, tam: 44),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(titulo, style: Mock.fuerte.copyWith(fontSize: 16)),
                Text(detalle, style: Mock.sub.copyWith(fontSize: 13)),
              ],
            ),
          ),
          const Icon(Icons.chevron_right_rounded, color: Mock.gris),
        ],
      ),
    );
  }
}

class _Leyenda extends StatelessWidget {
  const _Leyenda();

  @override
  Widget build(BuildContext context) {
    Widget item(Color c, IconData i, String t) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(i, size: 16, color: c),
        const SizedBox(width: 4),
        Text(t, style: const TextStyle(fontSize: 12, color: Colors.black54)),
      ],
    );
    return Wrap(
      spacing: 14,
      runSpacing: 6,
      children: [
        item(AppTheme.secondary, Icons.circle, 'Estás aquí'),
        item(Colors.deepOrange, Icons.home_rounded, 'Mi casa'),
        item(AppTheme.primary, Icons.location_on, 'Lavandería (tócala)'),
      ],
    );
  }
}
