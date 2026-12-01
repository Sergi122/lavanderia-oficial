import 'dart:async';

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/marcos/marco_web.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/contrato/modelos/actividades.dart';
import '../../../core/widgets/perfil_empleado_hoja.dart';
import '../../../core/routing/rutas_modulos.dart';
import '../../../core/sesion/auth_repository.dart';
import '../../../core/contrato/datos/lavanderia_repository.dart';
import '../../../core/contrato/datos/pedido_repository.dart';
import '../../../core/contrato/datos/intencion_pedido_repository.dart';
import '../../../core/contrato/datos/pedido_acciones.dart';
import '../../../core/widgets/soporte_dialogo.dart';
import '../../../core/contrato/modelos/app_user.dart';
import '../../../core/contrato/modelos/intencion_pedido.dart';
import '../../../core/contrato/modelos/lavanderia.dart';
import '../../../core/contrato/modelos/pedido.dart';
import '../../../core/escena_3d/ciudad_3d.dart';
import '../../../core/escena_3d/ciudad_3d_control.dart';
import '../../../core/contrato/datos/admin_empleados_repository.dart';
import '../../../core/contrato/datos/actividad_auto.dart';
import '../widgets/resumen_dia.dart';

/* Paleta de los paneles flotantes (estilo WareTrack: vidrio blanco, azul). */
const _tinta = Color(0xFF0A1C33);
const _gris = Color(0xFF5B6787);

/// Color de la app elegido por el admin (antes era un azul fijo).
Color get _azul => AppTheme.primary;

/// Actividad que el panel muestra para cada empleado (deducida de los pedidos
/// en cada build del panel; la leen el inspector y las listas).
Map<String, String> _actividadPanel = const {};
String actividadDe(AppUser e) => _actividadPanel[e.uid] ?? e.actividad;

/// Panel del admin en la web, dentro del marco de siempre (barra lateral con
/// Servicios, Empleados, Finanzas…): arriba cuatro indicadores, al centro la
/// ciudad 3D en su recuadro, debajo el seguimiento del pedido y a la derecha un
/// panel con pestañas (Detalle, Pedidos, Equipo, En obra). Nada flota sobre la
/// ciudad: así se mueve fluida y cada clic llega a donde uno apunta.
class AdminCiudadScreen extends ConsumerStatefulWidget {
  final Lavanderia lavanderia;
  final VoidCallback onSinWebGL;
  const AdminCiudadScreen({
    super.key,
    required this.lavanderia,
    required this.onSinWebGL,
  });

  @override
  ConsumerState<AdminCiudadScreen> createState() => _AdminCiudadScreenState();
}

class _AdminCiudadScreenState extends ConsumerState<AdminCiudadScreen> {
  final _control = Ciudad3DControl();
  Seleccion3D? _sel;
  String? _pedidoSeguido;
  int _pestana = 0;
  String _busqueda = '';

  // la ropa pasa de una máquina a otra con el tiempo: se recalcula cada minuto
  late final Timer _tic = Timer.periodic(
    const Duration(minutes: 1),
    (_) => setState(() {}),
  );

  @override
  void initState() {
    super.initState();
    _tic;
  }

  @override
  void dispose() {
    _tic.cancel();
    super.dispose();
  }

  Lavanderia get lav => widget.lavanderia;

  void _elegir(Seleccion3D? s, {bool volar = false}) {
    setState(() {
      _sel = s;
      if (s != null) _pestana = 0; // abre «Detalle»
      if (s?.tipo == 'pedido') _pedidoSeguido = s!.id;
    });
    if (volar && s != null) _control.enfocarObjeto(s.tipo, s.id);
  }

  Map<String, dynamic> _datos(
    List<AppUser> equipo,
    List<Pedido> pedidos,
    List<IntencionPedido> intenciones,
  ) => {
    'color':
        '#${(AppTheme.primary.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}',
    'lavanderia': {
      'nombre': lav.nombre,
      'lat': lav.lat,
      'lng': lav.lng,
      'maquinas': lav.maquinas,
    },
    'empleados': [
      for (final e in equipo)
        {'id': e.uid, 'nombre': e.nombre, 'actividad': actividadDe(e)},
    ],
    'pedidos': [
      for (final p in pedidos)
        if (p.estado != EstadoPedido.entregado && !p.entregaCompletada)
          {
            'id': p.id,
            'clienteId': p.clienteId,
            'cliente': p.clienteNombre,
            'estado': p.estado.name,
            'entrega': p.tipoEntrega.name,
            'etapa': p.etapaReparto.name,
            'conRepartidor': p.repartidorUid != null,
            'lat': p.recojoLat,
            'lng': p.recojoLng,
            'repLat': p.repartidorLat,
            'repLng': p.repartidorLng,
            'recibida': p.ropaRecibida,
            'recibidaPor': p.ropaRecibidaPor,
            'prendas': p.totalPrendas,
          },
    ],
    'intenciones': [for (final i in intenciones) i.toJson()],
    // Entregas en el mostrador de los últimos 3 min (el cliente vino a
    // recoger): la escena anima a quien la entregó y luego lo devuelve a lo
    // que estaba haciendo.
    'entregas': [
      for (final p in pedidos)
        if (p.estado == EstadoPedido.entregado && !p.necesitaRepartidor)
          if (_entregaReciente(p) case final c?)
            {'id': p.id, 'cliente': p.clienteNombre, 'porUid': c.porUid},
    ],
  };

  CambioEstado? _entregaReciente(Pedido p) {
    for (final c in p.historialEstados.reversed) {
      if (c.estado != EstadoPedido.entregado) continue;
      final f = c.fecha;
      if (f == null || DateTime.now().difference(f).inMinutes >= 3) return null;
      return c;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    escucharRespuestasSoporte(
      ref,
      () => context,
      alVer: () => _contactarSoporte(context),
    );
    final equipo =
        ref.watch(equipoActualProvider(lav.id)).valueOrNull ??
        const <AppUser>[];
    final pedidos =
        ref.watch(pedidosLavanderiaProvider(lav.id)).valueOrNull ??
        const <Pedido>[];
    final intenciones =
        ref.watch(intencionesLavanderiaProvider(lav.id)).valueOrNull ??
        const <IntencionPedido>[];
    final activos = pedidos
        .where(
          (p) => p.estado != EstadoPedido.entregado && !p.entregaCompletada,
        )
        .toList();
    _actividadPanel = actividadesAutomaticas(
      equipo,
      activos,
      maquinas: lav.maquinas,
    );
    final angosto = MediaQuery.sizeOf(context).width < MarcoWeb.anchoMinimo;

    Pedido? seguido;
    for (final p in activos) {
      if (p.id == _pedidoSeguido) seguido = p;
    }
    seguido ??= activos.isEmpty ? null : activos.first;

    final q = _busqueda.trim().toLowerCase();
    final filtrados = q.isEmpty
        ? activos
        : activos
              .where(
                (p) =>
                    p.id.toLowerCase().contains(q) ||
                    p.clienteNombre.toLowerCase().contains(q),
              )
              .toList();

    // La ciudad va en su propio recuadro y NADA se dibuja encima: así el
    // navegador no tiene que recomponer el iframe con cada animación de los
    // paneles y los clics llegan siempre a donde uno apunta.
    final ciudad = _Tarjeta(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          _BarraMapa(
            control: _control,
            onLocal: () => _elegir(const Seleccion3D('lavanderia', 'lav')),
          ),
          const Divider(height: 1),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(1, 0, 1, 1),
              child: Ciudad3DView(
                datos: _datos(equipo, pedidos, intenciones),
                control: _control,
                onSeleccion: _elegir,
                onSinWebGL: widget.onSinWebGL,
              ),
            ),
          ),
        ],
      ),
    );

    final panel = _PanelLateral(
      resenas: _ResenasLavanderia(lavanderiaId: lav.id),
      nResenas:
          ref.watch(calificacionesProvider(lav.id)).valueOrNull?.length ?? 0,
      pestana: _pestana,
      onPestana: (i) => setState(() => _pestana = i),
      detalle: _Inspector(
        sel: _sel ?? const Seleccion3D('lavanderia', 'lav'),
        lav: lav,
        equipo: equipo,
        pedidos: pedidos,
        intenciones: intenciones,
        onCerrar: () => setState(() => _sel = null),
        onVer: (s) => _elegir(s, volar: true),
      ),
      busqueda: _busqueda,
      activos: filtrados,
      totalActivos: activos.length,
      equipo: equipo,
      intenciones: intenciones
          .where((i) => i.estado == EstadoIntencion.armando)
          .toList(),
      onElegir: (s) => _elegir(s, volar: true),
    );

    final ahora = DateTime.now();
    final hora =
        '${ahora.hour.toString().padLeft(2, '0')}:${ahora.minute.toString().padLeft(2, '0')}';
    final horario = lav.horarioAtencion.estaVacio
        ? 'Horario sin definir'
        : lav.horarioAtencion.formatoLegible;

    return MarcoAdmin(
      ruta: '/admin',
      titulo: lav.nombre,
      subtitulo: '$horario · en vivo, actualizado $hora',
      acciones: [
        if (!angosto)
          _Buscador(
            onBuscar: (t) => setState(() {
              _busqueda = t;
              if (t.isNotEmpty) _pestana = 1;
            }),
          ),
        _Avisos(
          lav: lav,
          porRecibir: activos
              .where((p) => p.estado == EstadoPedido.recibido)
              .toList(),
          onElegirPedido: (p) =>
              _elegir(Seleccion3D('pedido', p.id), volar: true),
        ),
        Tooltip(
          message: 'Pedidos de hoy por estado',
          child: OutlinedButton.icon(
            onPressed: () => _verResumenDia(context),
            icon: const Icon(Icons.today_outlined, size: 18),
            label: const Text('Resumen'),
          ),
        ),
        Tooltip(
          message: 'Escribir al equipo de soporte y ver sus respuestas',
          child: Badge(
            isLabelVisible: ref.watch(respuestasSinVerProvider) > 0,
            label: Text('${ref.watch(respuestasSinVerProvider)}'),
            child: OutlinedButton.icon(
              onPressed: () => _contactarSoporte(context),
              icon: const Icon(Icons.support_agent_outlined, size: 18),
              label: const Text('Soporte'),
            ),
          ),
        ),
      ],
      child: angosto
          ? Column(
              children: [
                _Kpis(pedidos: pedidos, activos: activos, expandir: false),
                const SizedBox(height: 10),
                SizedBox(height: 300, child: ciudad),
                const SizedBox(height: 10),
                Expanded(child: panel),
                const SizedBox(height: 10),
              ],
            )
          : Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Column(
                children: [
                  _Kpis(pedidos: pedidos, activos: activos, expandir: true),
                  const SizedBox(height: 14),
                  Expanded(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Expanded(child: ciudad),
                              const SizedBox(height: 14),
                              _Seguimiento(
                                pedido: seguido,
                                onTap: (p) => _elegir(
                                  Seleccion3D('pedido', p.id),
                                  volar: true,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 14),
                        SizedBox(width: 360, child: panel),
                      ],
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  /// HU-38: resumen de los pedidos de hoy por estado (con los pedidos que el
  /// panel ya escucha; el diálogo se actualiza en vivo).
  Future<void> _verResumenDia(BuildContext context) => showDialog<void>(
    context: context,
    builder: (c) => AlertDialog(
      content: SizedBox(
        width: 600,
        child: Consumer(
          builder: (context, ref, _) => ResumenPedidosDia(
            pedidos:
                ref.watch(pedidosLavanderiaProvider(lav.id)).valueOrNull ??
                const <Pedido>[],
            onVerClientes: () {
              Navigator.pop(c);
              context.push('/admin/clientes');
            },
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(c),
          child: const Text('Cerrar'),
        ),
      ],
    ),
  );

  void _contactarSoporte(BuildContext context) {
    abrirSoporte(context, lavanderiaId: lav.id, lavanderiaNombre: lav.nombre);
  }
}

/* ───────────────────────── piezas de los paneles ───────────────────────── */

class _Vidrio extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  const _Vidrio({required this.child, this.padding = const EdgeInsets.all(14)});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.95),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _azul.withValues(alpha: 0.08)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF283C78).withValues(alpha: 0.12),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: child,
    );
  }
}

/// Tarjeta blanca de los paneles (antes «vidrio» flotando sobre la ciudad).
class _Tarjeta extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  const _Tarjeta({
    required this.child,
    this.padding = const EdgeInsets.all(14),
  });

  @override
  Widget build(BuildContext context) => _Vidrio(padding: padding, child: child);
}

/// Buscador de pedidos de la cabecera: filtra la pestaña «Pedidos» del panel.
class _Buscador extends StatefulWidget {
  final void Function(String) onBuscar;
  const _Buscador({required this.onBuscar});

  @override
  State<_Buscador> createState() => _BuscadorState();
}

class _BuscadorState extends State<_Buscador> {
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 300,
    height: 42,
    child: TextField(
      controller: _ctrl,
      onChanged: (t) {
        setState(() {});
        widget.onBuscar(t);
      },
      style: const TextStyle(fontSize: 13.5),
      decoration: InputDecoration(
        isDense: true,
        filled: true,
        fillColor: Colors.white,
        prefixIcon: const Icon(Icons.search, size: 20),
        suffixIcon: _ctrl.text.isEmpty
            ? null
            : IconButton(
                tooltip: 'Limpiar',
                icon: const Icon(Icons.close, size: 18),
                onPressed: () {
                  _ctrl.clear();
                  setState(() {});
                  widget.onBuscar('');
                },
              ),
        hintText: 'Buscar pedido por código o cliente…',
        contentPadding: const EdgeInsets.symmetric(vertical: 10),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: _gris.withValues(alpha: 0.25)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: _gris.withValues(alpha: 0.25)),
        ),
      ),
    ),
  );
}

class _Kpis extends StatelessWidget {
  final List<Pedido> pedidos;
  final List<Pedido> activos;

  /// En pantalla ancha reparten el ancho; en el celular se deslizan.
  final bool expandir;
  const _Kpis({
    required this.pedidos,
    required this.activos,
    required this.expandir,
  });

  @override
  Widget build(BuildContext context) {
    final hoy = DateTime.now();
    final deHoy = pedidos.where(
      (p) =>
          p.creadoEn != null &&
          p.creadoEn!.year == hoy.year &&
          p.creadoEn!.month == hoy.month &&
          p.creadoEn!.day == hoy.day,
    );
    final ingresosHoy = deHoy.fold<double>(0, (a, p) => a + p.costoTotal);
    final enCola = activos
        .where((p) => p.estado == EstadoPedido.recibido)
        .length;
    final lavando = activos
        .where((p) => p.estado == EstadoPedido.enProceso)
        .length;
    final listos = activos.where((p) => p.estado == EstadoPedido.listo).length;
    final items = [
      (
        Icons.inventory_2_outlined,
        'Pedidos en cola',
        '$enCola',
        '${deHoy.length} pedidos hoy',
        const Color(0xFFB7791F),
      ),
      (
        Icons.local_laundry_service_outlined,
        'Lavando ahora',
        '$lavando',
        'en las máquinas',
        _azul,
      ),
      (
        Icons.check_circle_outline,
        'Listos',
        '$listos',
        'esperan entrega',
        const Color(0xFF15803D),
      ),
      (
        Icons.payments_outlined,
        'Ingresos de hoy',
        'Bs ${ingresosHoy.toStringAsFixed(0)}',
        'de pedidos creados hoy',
        const Color(0xFF7C3AED),
      ),
    ];
    Widget kpi((IconData, String, String, String, Color) k) {
      final (icono, titulo, valor, pie, color) = k;
      return _Tarjeta(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icono, color: color, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    titulo,
                    style: const TextStyle(fontSize: 12, color: _gris),
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    valor,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: _tinta,
                    ),
                  ),
                  Text(
                    pie,
                    style: const TextStyle(fontSize: 11, color: _gris),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    if (expandir) {
      return Row(
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) const SizedBox(width: 12),
            Expanded(child: kpi(items[i])),
          ],
        ],
      );
    }
    return SizedBox(
      height: 84,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 4),
        itemCount: items.length,
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (_, i) => SizedBox(width: 190, child: kpi(items[i])),
      ),
    );
  }
}

/// Botones de la cámara, ENCIMA del recuadro de la ciudad (no sobre ella), con
/// una línea que explica cómo moverse.
class _BarraMapa extends StatelessWidget {
  final Ciudad3DControl control;
  final VoidCallback onLocal;
  const _BarraMapa({required this.control, required this.onLocal});

  @override
  Widget build(BuildContext context) {
    final angosto = MediaQuery.sizeOf(context).width < 1200;
    Widget b(IconData i, String t, VoidCallback f) => Tooltip(
      message: t,
      child: TextButton.icon(
        onPressed: f,
        style: TextButton.styleFrom(
          foregroundColor: _tinta,
          visualDensity: VisualDensity.compact,
          padding: const EdgeInsets.symmetric(horizontal: 10),
        ),
        icon: Icon(i, size: 18, color: _azul),
        label: Text(t, style: const TextStyle(fontSize: 12.5)),
      ),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Row(
        children: [
          b(Icons.storefront_outlined, 'Mi local', () {
            control.enfocar('lavanderia');
            onLocal();
          }),
          b(
            Icons.location_city_outlined,
            'Ver la ciudad',
            () => control.enfocar('ciudad'),
          ),
          const SizedBox(width: 4),
          IconButton(
            tooltip: 'Acercar',
            visualDensity: VisualDensity.compact,
            onPressed: () => control.zoom(1),
            icon: Icon(Icons.zoom_in, size: 20, color: _azul),
          ),
          IconButton(
            tooltip: 'Alejar',
            visualDensity: VisualDensity.compact,
            onPressed: () => control.zoom(-1),
            icon: Icon(Icons.zoom_out, size: 20, color: _azul),
          ),
          IconButton(
            tooltip: 'Girar la vista',
            visualDensity: VisualDensity.compact,
            onPressed: control.rotar,
            icon: Icon(
              Icons.rotate_90_degrees_ccw_outlined,
              size: 20,
              color: _azul,
            ),
          ),
          const Spacer(),
          if (!angosto)
            const Flexible(
              child: Text(
                'Arrastra para moverte · toca una persona o casa para ver su detalle',
                textAlign: TextAlign.right,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 11.5, color: _gris),
              ),
            ),
        ],
      ),
    );
  }
}

/// Contenido de la pestaña «Detalle»: lo que se tocó en la ciudad o en las
/// listas (por defecto, la lavandería).
class _Inspector extends ConsumerWidget {
  final Seleccion3D sel;
  final Lavanderia lav;
  final List<AppUser> equipo;
  final List<Pedido> pedidos;
  final List<IntencionPedido> intenciones;
  final VoidCallback onCerrar;
  final void Function(Seleccion3D) onVer;
  const _Inspector({
    required this.sel,
    required this.lav,
    required this.equipo,
    required this.pedidos,
    required this.intenciones,
    required this.onCerrar,
    required this.onVer,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    Widget cuerpo;
    switch (sel.tipo) {
      case 'empleado':
        final e = equipo.where((x) => x.uid == sel.id).firstOrNull;
        cuerpo = e == null
            ? const Text('Empleado no encontrado')
            : _InfoEmpleado(e: e, pedidos: pedidos);
      case 'pedido':
        final p = pedidos.where((x) => x.id == sel.id).firstOrNull;
        cuerpo = p == null
            ? const Text('El pedido ya no está activo')
            : _InfoPedido(p: p);
      case 'intencion':
        final i = intenciones.where((x) => x.clienteUid == sel.id).firstOrNull;
        cuerpo = _InfoIntencion(i: i);
      default:
        cuerpo = _InfoLavanderia(
          lav: lav,
          equipo: equipo,
          pedidos: pedidos,
          onVer: onVer,
        );
    }
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(4, 4, 4, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  switch (sel.tipo) {
                    'empleado' => 'EMPLEADO',
                    'pedido' => 'PEDIDO',
                    'intencion' => 'PEDIDO EN CONSTRUCCIÓN',
                    _ => 'MI LAVANDERÍA',
                  },
                  style: TextStyle(
                    fontSize: 10.5,
                    letterSpacing: 1.1,
                    fontWeight: FontWeight.w800,
                    color: _azul,
                  ),
                ),
              ),
              if (sel.tipo != 'lavanderia')
                TextButton.icon(
                  onPressed: onCerrar,
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    foregroundColor: _gris,
                  ),
                  icon: const Icon(Icons.arrow_back, size: 16),
                  label: const Text(
                    'Mi lavandería',
                    style: TextStyle(fontSize: 12),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          // Cambio instantáneo: un fundido aquí hacía que el panel "temblara"
          // al tocar varias cosas seguidas en la ciudad.
          KeyedSubtree(key: ValueKey(sel), child: cuerpo),
        ],
      ),
    );
  }
}

Widget _fila(String k, String v) => Padding(
  padding: const EdgeInsets.symmetric(vertical: 4),
  child: Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      SizedBox(
        width: 118,
        child: Text(k, style: const TextStyle(fontSize: 12.5, color: _gris)),
      ),
      Expanded(
        child: Text(
          v,
          textAlign: TextAlign.right,
          style: const TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: _tinta,
          ),
        ),
      ),
    ],
  ),
);

Widget _chip(String t, Color c) => Container(
  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
  decoration: BoxDecoration(
    color: c.withValues(alpha: 0.12),
    borderRadius: BorderRadius.circular(8),
  ),
  child: Text(
    t,
    style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: c),
  ),
);

class _InfoLavanderia extends ConsumerWidget {
  final Lavanderia lav;
  final List<AppUser> equipo;
  final List<Pedido> pedidos;
  final void Function(Seleccion3D) onVer;
  const _InfoLavanderia({
    required this.lav,
    required this.equipo,
    required this.pedidos,
    required this.onVer,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final promedio = ref
        .watch(calificacionPromedioProvider(lav.id))
        .valueOrNull;
    final entregados = pedidos
        .where((p) => p.estado == EstadoPedido.entregado)
        .length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          lav.nombre,
          style: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: _tinta,
          ),
        ),
        Text(
          lav.direccion,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 12, color: _gris),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            _chip(
              lav.activo ? 'Operando' : 'Desactivada',
              lav.activo ? const Color(0xFF15803D) : Colors.red,
            ),
            if (promedio != null)
              _chip(
                '★ ${promedio.toStringAsFixed(1)}',
                const Color(0xFFB7791F),
              ),
            if (lav.entregaDomicilio) _chip('Recojo a domicilio', _azul),
          ],
        ),
        const SizedBox(height: 10),
        _fila(
          'Horario',
          lav.horarioAtencion.estaVacio
              ? 'Sin definir (Editar)'
              : lav.horarioAtencion.formatoLegible,
        ),
        _fila('Pedidos entregados', '$entregados'),
        _fila('Envío base', 'Bs ${lav.costoEnvio.toStringAsFixed(0)}'),
        const Divider(height: 22),
        Text(
          'Equipo (${equipo.length})',
          style: const TextStyle(fontWeight: FontWeight.w800, color: _tinta),
        ),
        const SizedBox(height: 6),
        if (equipo.isEmpty)
          const Text(
            'Aún no tienes empleados. Contrata desde "Equipo".',
            style: TextStyle(fontSize: 12, color: _gris),
          ),
        for (final e in equipo)
          InkWell(
            onTap: () => onVer(Seleccion3D('empleado', e.uid)),
            borderRadius: BorderRadius.circular(10),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(
                children: [
                  Icon(
                    actividades[actividadDe(e)]?.$1 ?? Icons.person,
                    size: 18,
                    color: _azul,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      e.nombre,
                      style: const TextStyle(fontSize: 13, color: _tinta),
                    ),
                  ),
                  Text(
                    actividades[actividadDe(e)]?.$2 ?? actividadDe(e),
                    style: const TextStyle(fontSize: 11.5, color: _gris),
                  ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final s in lav.servicios.take(8))
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFFF2F4FA),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  s,
                  style: const TextStyle(fontSize: 11, color: _tinta),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _InfoEmpleado extends StatelessWidget {
  final AppUser e;
  final List<Pedido> pedidos;
  const _InfoEmpleado({required this.e, required this.pedidos});

  @override
  Widget build(BuildContext context) {
    final (icono, texto) =
        actividades[actividadDe(e)] ?? (Icons.person, actividadDe(e));
    final desde = (e.actividadEn == null || actividadDe(e) != e.actividad)
        ? null
        : DateTime.now().difference(e.actividadEn!).inMinutes;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            CircleAvatar(
              radius: 24,
              backgroundColor: _azul.withValues(alpha: 0.12),
              backgroundImage: e.fotoBase64.isNotEmpty
                  ? MemoryImage(base64Decode(e.fotoBase64))
                  : null,
              child: e.fotoBase64.isEmpty
                  ? Text(
                      e.nombre.isEmpty ? '?' : e.nombre[0],
                      style: TextStyle(
                        color: _azul,
                        fontWeight: FontWeight.w800,
                      ),
                    )
                  : null,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    e.nombre,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: _tinta,
                    ),
                  ),
                  Text(
                    e.telefono.isEmpty ? e.email : e.telefono,
                    style: const TextStyle(fontSize: 12, color: _gris),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: _azul.withValues(alpha: 0.07),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              Icon(icono, color: _azul),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  texto,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: _tinta,
                  ),
                ),
              ),
              if (desde != null)
                Text(
                  desde < 1 ? 'recién' : 'hace $desde min',
                  style: const TextStyle(fontSize: 11.5, color: _gris),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        _fila(
          'Salario mensual',
          e.salarioEmpleado == null
              ? 'Sin definir'
              : 'Bs ${e.salarioEmpleado!.toStringAsFixed(0)}',
        ),
        if (e.edad != null) _fila('Edad', '${e.edad} años'),
        _fila(
          'Pedidos en curso del local',
          '${pedidos.where((p) => p.estado == EstadoPedido.enProceso).length}',
        ),
        const SizedBox(height: 8),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: () => verPerfilEmpleado(context, e),
            icon: const Icon(Icons.person_outline, size: 18),
            label: const Text('Ver perfil completo'),
          ),
        ),
      ],
    );
  }
}

class _InfoPedido extends ConsumerWidget {
  final Pedido p;
  const _InfoPedido({required this.p});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    EstadoPedido? siguiente = switch (p.estado) {
      EstadoPedido.recibido => EstadoPedido.enProceso,
      EstadoPedido.enProceso => EstadoPedido.listo,
      EstadoPedido.listo =>
        p.necesitaRepartidor ? null : EstadoPedido.entregado,
      EstadoPedido.entregado => null,
    };
    if (p.estado == EstadoPedido.recibido && !p.ropaRecibida) siguiente = null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              '#${p.id.substring(0, 5).toUpperCase()}',
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: _tinta,
              ),
            ),
            const SizedBox(width: 8),
            _chip(p.estado.label, _azul),
          ],
        ),
        Text(
          p.clienteNombre.isEmpty ? 'Cliente' : p.clienteNombre,
          style: const TextStyle(fontSize: 13, color: _gris),
        ),
        const SizedBox(height: 10),
        _fila('Entrega', p.tipoEntrega.label),
        if (p.necesitaRepartidor)
          _fila(
            'Repartidor',
            p.repartidorUid == null
                ? 'Buscando…'
                : '${p.repartidorNombre} · ${p.etapaReparto.label}',
          ),
        if (p.direccionRecojo.isNotEmpty) _fila('Dirección', p.direccionRecojo),
        _fila('Ropa en el local', p.ropaRecibida ? 'Sí' : 'Todavía no'),
        _fila('Total', 'Bs ${p.costoTotal.toStringAsFixed(0)}'),
        const Divider(height: 20),
        for (final e in p.prendas.entries)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Row(
              children: [
                Icon(Icons.checkroom_outlined, size: 16, color: _azul),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(e.key, style: const TextStyle(fontSize: 12.5)),
                ),
                Text(
                  '×${e.value}',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ),
        if (p.notas.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              '“${p.notas}”',
              style: const TextStyle(fontSize: 12, color: _gris),
            ),
          ),
        const SizedBox(height: 12),
        if (puedeRegistrarPrendas(p))
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: () => abrirRegistrarPrendas(context, pedido: p),
              icon: const Icon(Icons.document_scanner_outlined),
              label: Text(
                esperaRopaDelCliente(p)
                    ? 'Recibir y registrar prendas (IA)'
                    : 'Registrar prendas (IA)',
              ),
            ),
          ),
        if (esperaRopaDelCliente(p))
          TextButton(
            onPressed: () => recibirRopa(ref, p),
            child: const Text('Solo marcar como recibida'),
          ),
        if (siguiente != null)
          SizedBox(
            width: double.infinity,
            child: FilledButton.tonalIcon(
              onPressed: () => avanzarPedido(
                ref,
                p,
                siguiente!,
              ).catchError((Object e) => avisarErrorPedido(context, e)),
              icon: const Icon(Icons.arrow_forward_rounded),
              label: Text('Marcar "${siguiente.label}"'),
            ),
          ),
      ],
    );
  }
}

class _InfoIntencion extends StatelessWidget {
  final IntencionPedido? i;
  const _InfoIntencion({required this.i});

  @override
  Widget build(BuildContext context) {
    if (i == null) return const Text('El cliente ya terminó.');
    final min = i!.actualizadoEn == null
        ? null
        : DateTime.now().difference(i!.actualizadoEn!).inMinutes;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          i!.clienteNombre,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: _tinta,
          ),
        ),
        const SizedBox(height: 6),
        Text(switch (i!.estado) {
          EstadoIntencion.armando => 'Está eligiendo prendas en tu lavandería ahora mismo. Si confirma, la casa se termina de construir; si sale, la obra se cancela.',
          EstadoIntencion.confirmada => 'Confirmó su pedido.',
          EstadoIntencion.cancelada => 'Salió sin confirmar.',
        }, style: const TextStyle(fontSize: 12.5, color: _gris)),
        if (min != null)
          _fila('Empezó', min < 1 ? 'hace instantes' : 'hace $min min'),
      ],
    );
  }
}

class _Seguimiento extends StatelessWidget {
  final Pedido? pedido;
  final void Function(Pedido) onTap;
  const _Seguimiento({required this.pedido, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = pedido;
    final pasos = p == null
        ? const <(String, IconData)>[]
        : p.necesitaRepartidor
        ? const [
            ('Confirmado', Icons.receipt_long_outlined),
            ('Recogido', Icons.two_wheeler_outlined),
            ('En el local', Icons.storefront_outlined),
            ('Lavando', Icons.local_laundry_service_outlined),
            ('Listo', Icons.check_circle_outline),
            ('Entregado', Icons.home_outlined),
          ]
        : const [
            ('Confirmado', Icons.receipt_long_outlined),
            ('Ropa recibida', Icons.move_to_inbox_outlined),
            ('Lavando', Icons.local_laundry_service_outlined),
            ('Listo', Icons.check_circle_outline),
            ('Entregado', Icons.done_all),
          ];
    int actual = 0;
    if (p != null) {
      if (p.necesitaRepartidor) {
        actual = switch (p.estado) {
          EstadoPedido.enProceso => 3,
          EstadoPedido.listo =>
            p.etapaReparto == EtapaReparto.devolviendo ? 4 : 4,
          EstadoPedido.entregado => 5,
          EstadoPedido.recibido =>
            p.ropaRecibida
                ? 2
                : (p.etapaReparto == EtapaReparto.recogido ? 1 : 0),
        };
      } else {
        actual = switch (p.estado) {
          EstadoPedido.recibido => p.ropaRecibida ? 1 : 0,
          EstadoPedido.enProceso => 2,
          EstadoPedido.listo => 3,
          EstadoPedido.entregado => 4,
        };
      }
    }
    return _Vidrio(
      child: p == null
          ? Row(
              children: [
                Icon(Icons.local_shipping_outlined, color: _azul),
                SizedBox(width: 10),
                Text(
                  'Seguimiento de pedidos · no hay pedidos activos',
                  style: TextStyle(color: _gris),
                ),
              ],
            )
          : InkWell(
              onTap: () => onTap(p),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.local_shipping_outlined,
                        color: _azul,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      const Text(
                        'Seguimiento del pedido',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: _tinta,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        '#${p.id.substring(0, 5).toUpperCase()} · ${p.clienteNombre.isEmpty ? 'Cliente' : p.clienteNombre.split(' ').first}',
                        style: const TextStyle(fontSize: 12, color: _gris),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      for (var i = 0; i < pasos.length; i++) ...[
                        Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            AnimatedContainer(
                              duration: const Duration(milliseconds: 300),
                              width: i == actual ? 34 : 28,
                              height: i == actual ? 34 : 28,
                              decoration: BoxDecoration(
                                color: i <= actual
                                    ? _azul
                                    : const Color(0xFFE6EAF5),
                                shape: BoxShape.circle,
                                boxShadow: i == actual
                                    ? [
                                        BoxShadow(
                                          color: _azul.withValues(alpha: 0.35),
                                          blurRadius: 12,
                                        ),
                                      ]
                                    : null,
                              ),
                              child: Icon(
                                pasos[i].$2,
                                size: 16,
                                color: i <= actual ? Colors.white : _gris,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              pasos[i].$1,
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: i == actual
                                    ? FontWeight.w800
                                    : FontWeight.w500,
                                color: i <= actual ? _tinta : _gris,
                              ),
                            ),
                          ],
                        ),
                        if (i < pasos.length - 1)
                          Expanded(
                            child: Container(
                              height: 3,
                              margin: const EdgeInsets.only(bottom: 18),
                              decoration: BoxDecoration(
                                color: i < actual
                                    ? _azul
                                    : const Color(0xFFE6EAF5),
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                          ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
    );
  }
}

/// Panel de la derecha con pestañas: Detalle (lo que se tocó), Pedidos,
/// Equipo y En obra. Tocar una fila lleva la cámara hasta ahí y abre su
/// detalle.
class _PanelLateral extends StatelessWidget {
  final int pestana;
  final void Function(int) onPestana;
  final Widget detalle;
  final String busqueda;
  final List<Pedido> activos;
  final int totalActivos;
  final List<AppUser> equipo;
  final List<IntencionPedido> intenciones;
  final void Function(Seleccion3D) onElegir;
  final Widget resenas;
  final int nResenas;
  const _PanelLateral({
    required this.resenas,
    required this.nResenas,
    required this.pestana,
    required this.onPestana,
    required this.detalle,
    required this.busqueda,
    required this.activos,
    required this.totalActivos,
    required this.equipo,
    required this.intenciones,
    required this.onElegir,
  });

  @override
  Widget build(BuildContext context) {
    final tabs = [
      (Icons.info_outline, 'Detalle', null),
      (Icons.receipt_long_outlined, 'Pedidos', totalActivos),
      (Icons.badge_outlined, 'Equipo', equipo.length),
      (Icons.construction_outlined, 'En obra', intenciones.length),
      (Icons.reviews_outlined, 'Reseñas', nResenas),
    ];
    Widget fila({
      required IconData icono,
      required String titulo,
      required String sub,
      required String etiqueta,
      required Color color,
      required VoidCallback onTap,
    }) => InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 6),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icono, size: 18, color: color),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    titulo,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: _tinta,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    sub,
                    style: const TextStyle(fontSize: 11.5, color: _gris),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            _chip(etiqueta, color),
            const Icon(Icons.chevron_right, size: 18, color: _gris),
          ],
        ),
      ),
    );
    final List<Widget> filas = switch (pestana) {
      1 => [
        for (final p in activos.take(40))
          fila(
            icono: p.necesitaRepartidor
                ? Icons.two_wheeler_outlined
                : Icons.directions_walk,
            titulo:
                '#${p.id.substring(0, 5).toUpperCase()} · ${p.clienteNombre.isEmpty ? 'Cliente' : p.clienteNombre}',
            sub:
                '${p.totalPrendas} prendas · ${p.necesitaRepartidor ? p.etapaReparto.label : 'lo trae el cliente'}',
            etiqueta: p.estado.label,
            color: switch (p.estado) {
              EstadoPedido.recibido => const Color(0xFFB7791F),
              EstadoPedido.enProceso => _azul,
              EstadoPedido.listo => const Color(0xFF15803D),
              EstadoPedido.entregado => _gris,
            },
            onTap: () => onElegir(Seleccion3D('pedido', p.id)),
          ),
      ],
      2 => [
        for (final e in equipo)
          fila(
            icono: actividades[actividadDe(e)]?.$1 ?? Icons.person,
            titulo: e.nombre,
            sub: e.telefono.isEmpty ? e.email : e.telefono,
            etiqueta: actividades[actividadDe(e)]?.$2 ?? actividadDe(e),
            color: actividadDe(e) == 'descanso' ? _gris : _azul,
            onTap: () => onElegir(Seleccion3D('empleado', e.uid)),
          ),
      ],
      3 => [
        for (final i in intenciones)
          fila(
            icono: Icons.construction_outlined,
            titulo: i.clienteNombre,
            sub: 'Está armando un pedido ahora',
            etiqueta: 'En obra',
            color: const Color(0xFFB7791F),
            onTap: () => onElegir(Seleccion3D('intencion', i.clienteUid)),
          ),
      ],
      _ => const [],
    };
    final vacio = switch (pestana) {
      1 =>
        busqueda.isNotEmpty
            ? 'Ningún pedido activo coincide con «$busqueda».'
            : 'No hay pedidos activos. Cuando un cliente pida, aparece aquí.',
      2 => 'Aún no tienes empleados. Contrátalos desde «Empleados».',
      _ => 'Nadie está armando un pedido en este momento.',
    };
    return _Tarjeta(
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Pestañas grandes, con número: se entienden sin explicar.
          Row(
            children: [
              for (var i = 0; i < tabs.length; i++)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: Material(
                      color: pestana == i
                          ? _azul.withValues(alpha: 0.1)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(10),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () => onPestana(i),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 7),
                          child: Column(
                            children: [
                              Badge(
                                isLabelVisible: (tabs[i].$3 ?? 0) > 0,
                                label: Text('${tabs[i].$3}'),
                                backgroundColor: pestana == i ? _azul : _gris,
                                child: Icon(
                                  tabs[i].$1,
                                  size: 20,
                                  color: pestana == i ? _azul : _gris,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                tabs[i].$2,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: pestana == i
                                      ? FontWeight.w800
                                      : FontWeight.w500,
                                  color: pestana == i ? _azul : _gris,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const Divider(height: 14),
          if (pestana == 1 && busqueda.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(left: 6, bottom: 4),
              child: Text(
                'Resultados para «$busqueda»: ${activos.length}',
                style: const TextStyle(fontSize: 12, color: _gris),
              ),
            ),
          Expanded(
            child: pestana == 0
                ? detalle
                : pestana == 4
                ? resenas
                : filas.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(
                        vacio,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: _gris, fontSize: 13),
                      ),
                    ),
                  )
                : ListView(children: filas),
          ),
        ],
      ),
    );
  }
}

/// Reseñas que dejan los clientes al calificar sus pedidos (RF-34).
class _ResenasLavanderia extends ConsumerStatefulWidget {
  final String lavanderiaId;
  const _ResenasLavanderia({required this.lavanderiaId});

  @override
  ConsumerState<_ResenasLavanderia> createState() => _ResenasLavanderiaState();
}

class _ResenasLavanderiaState extends ConsumerState<_ResenasLavanderia> {
  int _filtro = 0; // 0 = todas

  Widget _estrellas(double v, {double tam = 15}) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (var i = 1; i <= 5; i++)
        Icon(
          v >= i
              ? Icons.star_rounded
              : v >= i - 0.5
              ? Icons.star_half_rounded
              : Icons.star_outline_rounded,
          size: tam,
          color: const Color(0xFFF5A524),
        ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final todas =
        ref.watch(calificacionesProvider(widget.lavanderiaId)).valueOrNull ??
        const [];
    if (todas.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Text(
            'Todavía no tienes reseñas. Aparecen cuando un cliente califica su pedido entregado.',
            textAlign: TextAlign.center,
            style: TextStyle(color: _gris, fontSize: 13),
          ),
        ),
      );
    }
    final prom = todas.fold<int>(0, (a, c) => a + c.estrellas) / todas.length;
    final lista = _filtro == 0
        ? todas
        : todas.where((c) => c.estrellas == _filtro).toList();
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      children: [
        Row(
          children: [
            Text(
              prom.toStringAsFixed(1),
              style: const TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w800,
                color: _tinta,
              ),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _estrellas(prom, tam: 18),
                Text(
                  '${todas.length} reseña${todas.length == 1 ? '' : 's'}',
                  style: const TextStyle(fontSize: 12, color: _gris),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 4,
          children: [
            for (final n in [0, 5, 4, 3, 2, 1])
              ChoiceChip(
                visualDensity: VisualDensity.compact,
                label: Text(
                  n == 0
                      ? 'Todas'
                      : '$n★ (${todas.where((c) => c.estrellas == n).length})',
                  style: const TextStyle(fontSize: 12),
                ),
                selected: _filtro == n,
                onSelected: (_) => setState(() => _filtro = n),
              ),
          ],
        ),
        const SizedBox(height: 8),
        for (final c in lista)
          Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: c.estrellas <= 2
                  ? const Color(0xFFFDF0F0)
                  : const Color(0xFFF5F8FD),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    _estrellas(c.estrellas.toDouble()),
                    const Spacer(),
                    if (c.fecha != null)
                      Text(
                        '${c.fecha!.day.toString().padLeft(2, '0')}/${c.fecha!.month.toString().padLeft(2, '0')}/${c.fecha!.year}',
                        style: const TextStyle(fontSize: 11.5, color: _gris),
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  c.comentario.trim().isEmpty
                      ? 'Calificó sin dejar comentario.'
                      : '«${c.comentario.trim()}»',
                  style: TextStyle(
                    fontSize: 13,
                    color: c.comentario.trim().isEmpty ? _gris : _tinta,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Selector de actividad del empleado (también lo usa su propio panel).
class SelectorActividad extends ConsumerWidget {
  const SelectorActividad({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final u = ref.watch(currentAppUserProvider).valueOrNull;
    if (u == null) return const SizedBox.shrink();
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final e in actividades.entries)
          ChoiceChip(
            avatar: Icon(
              e.value.$1,
              size: 18,
              color: u.actividad == e.key ? Colors.white : AppTheme.primary,
            ),
            label: Text(e.value.$2),
            selected: u.actividad == e.key,
            selectedColor: AppTheme.primary,
            labelStyle: TextStyle(
              color: u.actividad == e.key ? Colors.white : null,
              fontWeight: FontWeight.w600,
            ),
            showCheckmark: false,
            onSelected: (_) =>
                ref.read(authRepositoryProvider).cambiarActividad(u.uid, e.key),
          ),
      ],
    );
  }
}

/// Campana del panel: lo que espera al admin (ropa por recibir y gente que
/// pidió trabajar). Cada aviso lleva directo a donde se resuelve.
class _Avisos extends ConsumerWidget {
  final Lavanderia lav;
  final List<Pedido> porRecibir;
  final void Function(Pedido) onElegirPedido;
  const _Avisos({
    required this.lav,
    required this.porRecibir,
    required this.onElegirPedido,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final solicitudes =
        ref.watch(solicitudesEmpleadoPendientesProvider(lav.id)).valueOrNull ??
        const [];
    final total = porRecibir.length + solicitudes.length;
    return PopupMenuButton<Object>(
      tooltip: 'Avisos',
      onSelected: (v) {
        if (v is Pedido) onElegirPedido(v);
        if (v == 'empleados') context.push('/admin/empleados');
      },
      itemBuilder: (_) => [
        if (total == 0)
          const PopupMenuItem(
            enabled: false,
            child: Text('No tienes avisos nuevos.'),
          ),
        for (final p in porRecibir.take(8))
          PopupMenuItem(
            value: p,
            child: ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.local_laundry_service_outlined),
              title: Text('Ropa por recibir · ${p.clienteNombre}'),
              subtitle: Text(
                p.tipoEntrega == TipoEntrega.recojoDomicilio
                    ? 'Recojo a domicilio'
                    : 'La trae el cliente',
              ),
            ),
          ),
        if (solicitudes.isNotEmpty)
          PopupMenuItem(
            value: 'empleados',
            child: ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.badge_outlined),
              title: Text(
                solicitudes.length == 1
                    ? '1 persona quiere trabajar contigo'
                    : '${solicitudes.length} personas quieren trabajar contigo',
              ),
              subtitle: const Text('Revisar en Empleados'),
            ),
          ),
      ],
      child: Badge(
        isLabelVisible: total > 0,
        label: Text('$total'),
        child: const Icon(Icons.notifications_none_rounded, color: _tinta),
      ),
    );
  }
}
