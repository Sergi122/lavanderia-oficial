import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/sesion/auth_repository.dart';
import '../../../core/contrato/datos/pedido_repository.dart';
import '../../../core/widgets/dashboard_widgets.dart';
import '../../../core/widgets/ui_mock.dart';
import '../../../core/contrato/datos/lavanderia_repository.dart';
import '../../../core/contrato/datos/pedido_acciones.dart';
import '../../../core/contrato/modelos/pedido.dart';
import '../../../core/widgets/orden_card.dart';
import '../datos/alertas_pedido.dart';
import '../widgets/detalle_pedido_sheet.dart';

const _frasesMotivacionales = [
  '💪 Cada postulación te acerca más a tu próximo trabajo.',
  '🌟 Tu experiencia vale — sigue buscando, el trabajo indicado va a aparecer.',
  '🚀 Un perfil completo (foto, CV) llama mucho más la atención de los admins.',
  '☀️ Hoy puede ser el día en que un admin te contrate directo desde la bolsa.',
  '🧺 Las lavanderías siempre necesitan gente confiable — esa eres tú.',
];

class EmployeeHomeScreen extends ConsumerWidget {
  const EmployeeHomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appUser = ref.watch(currentAppUserProvider).valueOrNull;
    final lavanderiaId = appUser?.lavanderiaId;

    final lav = lavanderiaId == null
        ? null
        : ref.watch(lavanderiaPorIdProvider(lavanderiaId)).valueOrNull;
    final nombre = appUser?.nombre ?? '';

    return Scaffold(
      bottomNavigationBar: NavMock(
        actual: 0,
        items: const [
          (icono: Icons.inventory_2_outlined, texto: 'Pedidos'),
          (icono: Icons.work_outline_rounded, texto: 'Convocatorias'),
          (icono: Icons.headset_mic_outlined, texto: 'Soporte'),
          (icono: Icons.person_outline_rounded, texto: 'Perfil'),
        ],
        onElegir: (i) {
          switch (i) {
            case 1:
              context.push('/empleado/convocatorias');
            case 2:
              context.push('/cliente/asistencia');
            case 3:
              context.push('/empleado/perfil');
          }
        },
      ),
      body: Column(
        children: [
          EncabezadoMock(
            antetitulo: lavanderiaId == null
                ? 'Hola, ${nombre.split(' ').first}'
                : 'Turno de hoy',
            titulo: lavanderiaId == null
                ? 'Buscando trabajo'
                : (lav?.nombre ?? 'Mi lavandería'),
            acciones: [
              GestureDetector(
                onTap: () => context.push('/empleado/perfil'),
                child: Iniciales(nombre, tam: 44),
              ),
              BotonCirculo(
                icono: Icons.logout_rounded,
                tam: 44,
                tooltip: 'Cerrar sesión',
                onTap: () => ref.read(authRepositoryProvider).cerrarSesion(),
              ),
            ],
          ),
          if (lavanderiaId != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
              child: Row(
                children: [
                  Expanded(
                    child: _Atajo(
                      icono: Icons.storefront_outlined,
                      texto: 'Mostrador',
                      onTap: () => context.push('/empleado/presencial'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _Atajo(
                      icono: Icons.timelapse_rounded,
                      texto: 'Mi actividad',
                      onTap: () => context.push('/empleado/actividad'),
                    ),
                  ),
                ],
              ),
            )
          else
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
              child: _Atajo(
                icono: Icons.local_laundry_service_outlined,
                texto: 'Pedir lavado',
                onTap: () => context.push('/cliente/realizar-pedido'),
              ),
            ),
          Expanded(child: _cuerpo(lavanderiaId)),
        ],
      ),
    );
  }

  Widget _cuerpo(String? lavanderiaId) {
    return Builder(
      builder: (context) {
        return lavanderiaId == null
            ? const _PanelSinTrabajo()
            : Consumer(
                builder: (context, ref, _) {
                  final pedidosAsync = ref.watch(
                    pedidosLavanderiaProvider(lavanderiaId),
                  );
                  return pedidosAsync.when(
                    loading: () =>
                        const Center(child: CircularProgressIndicator()),
                    error: (e, _) =>
                        Center(child: Text('Error al cargar pedidos: $e')),
                    data: (pedidos) => _ColaEmpleado(pedidos: pedidos),
                  );
                },
              );
      },
    );
  }
}

enum _Filtro { porRecibir, enCola, lavando, listos, atrasados, todos }

/// Cola del empleado: qué está haciendo (lo ve el admin en 3D), resumen del
/// día, filtros por etapa, búsqueda y pedidos más antiguos primero.
class _ColaEmpleado extends StatefulWidget {
  final List<Pedido> pedidos;
  const _ColaEmpleado({required this.pedidos});

  @override
  State<_ColaEmpleado> createState() => _ColaEmpleadoState();
}

class _ColaEmpleadoState extends State<_ColaEmpleado> {
  _Filtro _filtro = _Filtro.porRecibir;
  String _q = '';

  bool _pasa(Pedido p, [_Filtro? filtro]) => switch (filtro ?? _filtro) {
    _Filtro.porRecibir => p.estado == EstadoPedido.recibido && !p.ropaRecibida,
    _Filtro.enCola => p.estado == EstadoPedido.recibido && p.ropaRecibida,
    _Filtro.lavando => p.estado == EstadoPedido.enProceso,
    _Filtro.listos => p.estado == EstadoPedido.listo,
    _Filtro.atrasados => pedidoAtrasado(p),
    _Filtro.todos => true,
  };

  @override
  Widget build(BuildContext context) {
    final todos = widget.pedidos;
    final hoy = DateTime.now();
    bool esHoy(DateTime? d) =>
        d != null &&
        d.year == hoy.year &&
        d.month == hoy.month &&
        d.day == hoy.day;
    final cuenta = {
      for (final f in _Filtro.values) f: todos.where((p) => _pasa(p, f)).length,
    };
    final q = _q.toLowerCase();
    final lista =
        todos
            .where((p) => _pasa(p))
            .where(
              (p) =>
                  q.isEmpty ||
                  p.id.toLowerCase().contains(q) ||
                  p.clienteNombre.toLowerCase().contains(q),
            )
            .toList()
          // el más antiguo primero: así nada se queda olvidado al fondo
          ..sort((a, b) => (a.creadoEn ?? hoy).compareTo(b.creadoEn ?? hoy));
    const etiquetas = {
      _Filtro.porRecibir: 'Por recibir',
      _Filtro.enCola: 'En cola',
      _Filtro.lavando: 'Lavando',
      _Filtro.listos: 'Listos',
      _Filtro.atrasados: 'Más de 24 h',
      _Filtro.todos: 'Todos',
    };
    final atrasados = cuenta[_Filtro.atrasados] ?? 0;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      children: [
        Row(
          children: [
            Expanded(
              child: DatoMock(
                valor:
                    '${todos.where((p) => esHoy(p.ropaRecibidaEn) || (p.necesitaRepartidor && esHoy(p.creadoEn) && p.ropaRecibida)).length}',
                etiqueta: 'Recibidos',
                color: Mock.azul,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: DatoMock(
                valor: '${cuenta[_Filtro.lavando]}',
                etiqueta: 'En máquinas',
                color: Mock.verde,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: DatoMock(
                valor: '${cuenta[_Filtro.listos]}',
                etiqueta: 'Por entregar',
                color: Mock.naranja,
              ),
            ),
          ],
        ),
        if (atrasados > 0) ...[
          const SizedBox(height: 12),
          _AvisoAtrasados(
            cantidad: atrasados,
            onVer: () => setState(() => _filtro = _Filtro.atrasados),
          ),
        ],
        const SizedBox(height: 14),
        ChipsMock(
          opciones: [
            for (final f in _Filtro.values)
              (cuenta[f] ?? 0) > 0
                  ? '${etiquetas[f]} ${cuenta[f]}'
                  : etiquetas[f]!,
          ],
          elegido: _filtro.index,
          onElegir: (i) => setState(() => _filtro = _Filtro.values[i]),
        ),
        const SizedBox(height: 12),
        BuscadorMock(
          pista: 'Buscar por código o cliente',
          onChanged: (v) => setState(() => _q = v.trim()),
        ),
        const SizedBox(height: 12),
        if (lista.isEmpty)
          const Padding(
            padding: EdgeInsets.only(top: 24),
            child: EstadoVacio(
              icono: Icons.inbox_outlined,
              mensaje: 'Nada en esta etapa por ahora.',
            ),
          ),
        for (var i = 0; i < lista.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child:
                Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _Espera(pedido: lista[i]),
                        GestureDetector(
                          onTap: () => mostrarDetallePedido(context, lista[i]),
                          child: OrdenCard(
                            pedido: lista[i],
                            onDetalle: () =>
                                mostrarDetallePedido(context, lista[i]),
                          ),
                        ),
                      ],
                    )
                    .animate()
                    .fadeIn(delay: (i * 60).ms, duration: 300.ms)
                    .slideX(begin: 0.05, end: 0),
          ),
      ],
    );
  }
}

class _Atajo extends StatelessWidget {
  final IconData icono;
  final String texto;
  final VoidCallback onTap;
  const _Atajo({required this.icono, required this.texto, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return TarjetaMock(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        children: [
          IconoCaja(icono, tam: 30),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              texto,
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                color: Mock.tinta,
              ),
            ),
          ),
          const Icon(Icons.chevron_right_rounded, color: Mock.gris, size: 20),
        ],
      ),
    );
  }
}

/// Cuánto lleva esperando el pedido; en naranja si ya pasó un día.
class _Espera extends StatelessWidget {
  final Pedido pedido;
  const _Espera({required this.pedido});

  @override
  Widget build(BuildContext context) {
    final c = pedido.creadoEn;
    if (c == null) return const SizedBox.shrink();
    final d = DateTime.now().difference(c);
    final txt = d.inMinutes < 60
        ? 'hace ${d.inMinutes} min'
        : d.inHours < 24
        ? 'hace ${d.inHours} h'
        : 'hace ${d.inDays} día${d.inDays == 1 ? '' : 's'}';
    final tarde = pedidoAtrasado(pedido);
    return Padding(
      padding: const EdgeInsets.only(left: 6, bottom: 4),
      child: Row(
        children: [
          if (tarde) ...[const ChipAtrasado(), const SizedBox(width: 6)],
          Expanded(
            child: Text(
              '${pedido.presencial ? 'Mostrador · ' : ''}${esperaRopaDelCliente(pedido) ? 'Esperando que el cliente traiga la ropa · ' : ''}$txt',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: tarde ? FontWeight.w800 : FontWeight.w500,
                color: tarde ? Colors.deepOrange : Colors.black45,
              ),
            ),
          ),
          InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () => mostrarDetallePedido(context, pedido),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.history, size: 14, color: AppTheme.primary),
                  const SizedBox(width: 3),
                  Text(
                    'Historial${pedido.historialEstados.isEmpty ? '' : ' (${pedido.historialEstados.length})'}',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.primary,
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

/// HU-66: aviso arriba de la cola con los pedidos de más de 24 h.
class _AvisoAtrasados extends StatelessWidget {
  final int cantidad;
  final VoidCallback onVer;
  const _AvisoAtrasados({required this.cantidad, required this.onVer});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.deepOrange.withValues(alpha: 0.10),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        key: const Key('aviso-24h'),
        borderRadius: BorderRadius.circular(16),
        onTap: onVer,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
          child: Row(
            children: [
              const Icon(Icons.warning_amber_rounded, color: Colors.deepOrange),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  cantidad == 1
                      ? '1 pedido lleva más de 24 h sin entregarse'
                      : '$cantidad pedidos llevan más de 24 h sin entregarse',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: Colors.deepOrange,
                  ),
                ),
              ),
              const Text(
                'Ver',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: Colors.deepOrange,
                ),
              ),
              const Icon(Icons.chevron_right, color: Colors.deepOrange),
            ],
          ),
        ),
      ),
    );
  }
}

class _PanelSinTrabajo extends StatelessWidget {
  const _PanelSinTrabajo();

  @override
  Widget build(BuildContext context) {
    final frase =
        _frasesMotivacionales[Random().nextInt(_frasesMotivacionales.length)];

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [AppTheme.primary, AppTheme.secondary],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Text(
            frase,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w600,
              fontSize: 15,
            ),
          ),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppTheme.primary.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(16),
          ),
          child: const Text(
            'No estás trabajando en ninguna lavandería ahora mismo. Cualquier '
            'admin puede verte en su bolsa de "empleados disponibles" y '
            'contratarte directo, o puedes revisar las convocatorias abiertas '
            'y postular.',
            style: TextStyle(color: Colors.black87),
          ),
        ),
        const SizedBox(height: 20),
        OutlinedButton.icon(
          onPressed: () => context.push('/empleado/perfil'),
          icon: const Icon(Icons.person_outline),
          label: const Text('Completar mi perfil'),
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: () => context.push('/empleado/convocatorias'),
          icon: const Icon(Icons.badge_outlined),
          label: const Text('Ver convocatorias abiertas'),
        ),
      ],
    );
  }
}
