import 'dart:convert';

import 'package:flutter/material.dart';

import '../../../core/widgets/ui_mock.dart';
import '../../../core/marcos/marco_web.dart';
import '../../../core/sesion/auth_repository.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../../core/contrato/datos/afiliacion_repository.dart';
import '../../../core/contrato/modelos/lavanderia.dart';
import '../../../core/contrato/modelos/solicitud_lavanderia.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/contrato/modelos/app_user.dart';
import '../../../core/contrato/modelos/pedido.dart';
import '../../../core/contrato/datos/soporte_repository.dart';
import '../../../core/contrato/modelos/ticket_soporte.dart';
import '../../../core/widgets/revision_solicitudes.dart';
import '../datos/superadmin_repository.dart';

class SuperadminHomeScreen extends ConsumerWidget {
  const SuperadminHomeScreen({super.key});

  static const _secciones = [
    (Icons.people_alt_outlined, 'Cuentas', 'Usuarios de toda la plataforma'),
    (
      Icons.storefront_outlined,
      'Lavanderías por aprobar',
      'Revisa identidad y local, y aprueba o rechaza',
    ),
    (
      Icons.local_shipping_outlined,
      'Repartidores por aprobar',
      'Revisa documentos y moto, y aprueba o rechaza',
    ),
    (
      Icons.store_mall_directory_outlined,
      'Lavanderías',
      'Mapa de la red y lista para elegir rápido',
    ),
    (Icons.two_wheeler_outlined, 'Repartidores', 'Repartidores activos'),
    (Icons.inventory_2_outlined, 'Pedidos', 'Todos los pedidos de la red'),
    (
      Icons.headset_mic_outlined,
      'Tickets',
      'Asistencia a clientes, empleados y admins',
    ),
    (Icons.bar_chart_rounded, 'Estadísticas', 'Cómo va la plataforma'),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final angosta = MediaQuery.sizeOf(context).width < MarcoWeb.anchoMinimo;
    return DefaultTabController(
      length: _secciones.length,
      child: Builder(
        builder: (context) {
          final c = DefaultTabController.of(context);
          return AnimatedBuilder(
            animation: c,
            builder: (context, _) => MarcoWeb(
              titulo: angosta ? 'Panel del CEO' : _secciones[c.index].$2,
              subtitulo: _secciones[c.index].$3,
              actual: c.index,
              items: [
                for (var i = 0; i < _secciones.length; i++)
                  (
                    icono: _secciones[i].$1,
                    texto: _secciones[i].$2,
                    onTap: () => c.animateTo(i),
                  ),
              ],
              acciones: [
                if (angosta)
                  BotonCirculo(
                    icono: Icons.logout_rounded,
                    tooltip: 'Cerrar sesión',
                    onTap: () =>
                        ref.read(authRepositoryProvider).cerrarSesion(),
                  ),
              ],
              child: Column(
                children: [
                  if (angosta)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
                      child: ChipsDeTabs(
                        opciones: [for (final x in _secciones) x.$2],
                      ),
                    ),
                  const Expanded(
                    child: TabBarView(
                      // se navega con la barra lateral; así arrastrar el mapa no cambia de pestaña
                      physics: NeverScrollableScrollPhysics(),
                      children: [
                        _TabUsuarios(),
                        ListaSolicitudesLavanderia(),
                        ListaSolicitudesRepartidor(),
                        _TabMapa(),
                        _TabRepartidores(),
                        _TabPedidos(),
                        _TabSoporte(),
                        _TabMetricas(),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _TabUsuarios extends ConsumerStatefulWidget {
  const _TabUsuarios();

  @override
  ConsumerState<_TabUsuarios> createState() => _TabUsuariosState();
}

class _TabUsuariosState extends ConsumerState<_TabUsuarios> {
  final _busquedaCtrl = TextEditingController();

  @override
  void dispose() {
    _busquedaCtrl.dispose();
    super.dispose();
  }

  Future<void> _abrirDetalle(AppUser usuario) async {
    var rolSeleccionado = usuario.role;
    await showModalBottomSheet(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                usuario.nombre,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                ),
              ),
              Text(
                usuario.email,
                style: const TextStyle(color: Colors.black54),
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<UserRole>(
                initialValue: rolSeleccionado,
                decoration: const InputDecoration(labelText: 'Rol'),
                items: [
                  for (final r in UserRole.values)
                    DropdownMenuItem(value: r, child: Text(r.name)),
                ],
                onChanged: (v) => setState(() => rolSeleccionado = v!),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () async {
                        await ref
                            .read(superadminRepositoryProvider)
                            .cambiarRol(usuario.uid, rolSeleccionado);
                        if (context.mounted) Navigator.of(context).pop();
                      },
                      child: const Text('Guardar rol'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () async {
                        var motivo = '';
                        if (usuario.activo) {
                          final ctrl = TextEditingController();
                          final ok = await showDialog<bool>(
                            context: context,
                            builder: (c) => AlertDialog(
                              title: Text('¿Suspender a ${usuario.nombre}?'),
                              content: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Text(
                                    'No podrá iniciar sesión hasta que la reactives.',
                                  ),
                                  const SizedBox(height: 12),
                                  TextField(
                                    controller: ctrl,
                                    autofocus: true,
                                    decoration: const InputDecoration(
                                      labelText:
                                          'Motivo (lo verá al intentar entrar)',
                                    ),
                                  ),
                                ],
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.pop(c, false),
                                  child: const Text('Cancelar'),
                                ),
                                FilledButton(
                                  style: FilledButton.styleFrom(
                                    backgroundColor: Colors.red,
                                  ),
                                  onPressed: () => Navigator.pop(c, true),
                                  child: const Text('Suspender cuenta'),
                                ),
                              ],
                            ),
                          );
                          if (ok != true) return;
                          motivo = ctrl.text.trim();
                        }
                        await ref
                            .read(superadminRepositoryProvider)
                            .toggleActivoUsuario(
                              usuario.uid,
                              !usuario.activo,
                              motivo: motivo,
                            );
                        if (context.mounted) Navigator.of(context).pop();
                      },
                      style: OutlinedButton.styleFrom(
                        foregroundColor: usuario.activo
                            ? Colors.red
                            : Colors.green,
                      ),
                      child: Text(
                        usuario.activo
                            ? 'Suspender cuenta'
                            : 'Reactivar cuenta',
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final usuariosAsync = ref.watch(todosLosUsuariosProvider);

    return usuariosAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('Error: $e')),
      data: (usuarios) {
        final query = _busquedaCtrl.text.trim().toLowerCase();
        final filtrados = query.isEmpty
            ? usuarios
            : usuarios
                  .where(
                    (u) =>
                        u.nombre.toLowerCase().contains(query) ||
                        u.email.toLowerCase().contains(query),
                  )
                  .toList();
        final activas = usuarios.where((u) => u.activo).length;
        final admins = usuarios.where((u) => u.role == UserRole.admin).length;
        final reps = usuarios
            .where((u) => u.role == UserRole.repartidor)
            .length;
        return LayoutBuilder(
          builder: (context, c) {
            final ancho = c.maxWidth >= 760;
            const cab = TextStyle(
              color: Mock.gris,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.4,
            );
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
              children: [
                GridView.count(
                  crossAxisCount: ancho ? 4 : 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: ancho ? 2.0 : 1.5,
                  children: [
                    DatoMock(
                      valor: '$activas',
                      etiqueta: 'Cuentas activas',
                      icono: Icons.people_alt_outlined,
                      color: Mock.azul,
                    ),
                    DatoMock(
                      valor: '$admins',
                      etiqueta: 'Admins de lavandería',
                      icono: Icons.storefront_outlined,
                      color: Mock.verde,
                    ),
                    DatoMock(
                      valor: '$reps',
                      etiqueta: 'Repartidores',
                      icono: Icons.two_wheeler_outlined,
                      color: Mock.naranja,
                    ),
                    DatoMock(
                      valor: '${usuarios.length - activas}',
                      etiqueta: 'Suspendidas',
                      icono: Icons.block_rounded,
                      color: Mock.rojo,
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                BuscadorMock(
                  pista: 'Buscar por nombre o correo',
                  controller: _busquedaCtrl,
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: 14),
                TarjetaMock(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(18, 14, 18, 10),
                        child: Row(
                          children: [
                            const Expanded(
                              flex: 4,
                              child: Text('NOMBRE', style: cab),
                            ),
                            if (ancho)
                              const Expanded(
                                flex: 4,
                                child: Text('CORREO', style: cab),
                              ),
                            const Expanded(
                              flex: 2,
                              child: Text('ROL', style: cab),
                            ),
                            const Expanded(
                              flex: 3,
                              child: Text('ESTADO', style: cab),
                            ),
                            const Expanded(
                              flex: 2,
                              child: Text('ACCIÓN', style: cab),
                            ),
                          ],
                        ),
                      ),
                      for (final u in filtrados) ...[
                        const Divider(height: 1, color: Mock.borde),
                        InkWell(
                          onTap: () => _abrirDetalle(u),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 10,
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  flex: 4,
                                  child: Row(
                                    children: [
                                      Iniciales(u.nombre, tam: 34),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Text(
                                          u.nombre,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: Mock.fuerte.copyWith(
                                            fontSize: 14,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (ancho)
                                  Expanded(
                                    flex: 4,
                                    child: Text(
                                      u.email,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Mock.tinta,
                                        fontSize: 13.5,
                                      ),
                                    ),
                                  ),
                                Expanded(
                                  flex: 2,
                                  child: Text(
                                    u.role.name[0].toUpperCase() +
                                        u.role.name.substring(1),
                                    style: const TextStyle(
                                      color: Mock.tinta,
                                      fontSize: 13.5,
                                    ),
                                  ),
                                ),
                                Expanded(
                                  flex: 3,
                                  child: Align(
                                    alignment: Alignment.centerLeft,
                                    child: PildoraEstado(
                                      u.activo ? 'Activa' : 'Suspendida',
                                      color: u.activo ? Mock.exito : Mock.rojo,
                                    ),
                                  ),
                                ),
                                Expanded(
                                  flex: 2,
                                  child: Align(
                                    alignment: Alignment.centerLeft,
                                    child: TextButton(
                                      onPressed: () => _abrirDetalle(u),
                                      style: TextButton.styleFrom(
                                        foregroundColor: u.activo
                                            ? Mock.rojo
                                            : Mock.azul,
                                        backgroundColor:
                                            (u.activo ? Mock.rojo : Mock.azul)
                                                .withValues(alpha: 0.1),
                                      ),
                                      child: Text(
                                        u.activo ? 'Suspender' : 'Reactivar',
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

/// Mapa de la red: lavanderías activas (azul), desactivadas (gris) y
/// solicitudes de apertura pendientes (naranja). Tocar un pin muestra su ficha.
class _TabMapa extends ConsumerStatefulWidget {
  const _TabMapa();

  @override
  ConsumerState<_TabMapa> createState() => _TabMapaState();
}

class _TabMapaState extends ConsumerState<_TabMapa> {
  final _mapa = MapController();
  Lavanderia? _sel;
  String? _selSolicitud;
  bool _verInactivas = true, _verSolicitudes = true;
  String _buscar = '';

  static const _activa = Color(0xFF2F6FE0);
  static const _inactiva = Color(0xFF8A97A8);
  static const _pendiente = Color(0xFFF59E0B);

  Widget _pin(Color c, IconData i, bool elegido) => AnimatedScale(
    scale: elegido ? 1.25 : 1,
    duration: const Duration(milliseconds: 150),
    child: Container(
      decoration: BoxDecoration(
        color: c,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 3),
        boxShadow: const [BoxShadow(blurRadius: 6, color: Colors.black26)],
      ),
      child: Icon(i, color: Colors.white, size: 18),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final lavs =
        ref.watch(todasLasLavanderiasProvider).valueOrNull ??
        const <Lavanderia>[];
    final sols =
        ref.watch(solicitudesLavanderiaPendientesProvider).valueOrNull ??
        const [];
    final conUbic = lavs.where((l) => l.lat != 0 || l.lng != 0).toList();
    final activas = conUbic.where((l) => l.activo).length;
    final puntos = [
      for (final l in conUbic) LatLng(l.lat, l.lng),
      for (final s in sols)
        if (s.lat != 0 || s.lng != 0) LatLng(s.lat, s.lng),
    ];
    final selSol = sols
        .where((s) => s.propietarioUid == _selSolicitud)
        .firstOrNull;

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              PildoraEstado('$activas activas', color: _activa),
              FilterChip(
                label: Text('${conUbic.length - activas} desactivadas'),
                selected: _verInactivas,
                onSelected: (v) => setState(() => _verInactivas = v),
              ),
              FilterChip(
                label: Text('${sols.length} solicitudes pendientes'),
                selected: _verSolicitudes,
                onSelected: (v) => setState(() => _verSolicitudes = v),
              ),
              TextButton.icon(
                onPressed: puntos.isEmpty
                    ? null
                    : () => _mapa.fitCamera(
                        CameraFit.coordinates(
                          coordinates: puntos,
                          padding: const EdgeInsets.all(60),
                          maxZoom: 15,
                        ),
                      ),
                icon: const Icon(Icons.zoom_out_map),
                label: const Text('Ver todas'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Expanded(
            child: _conLista(
              context,
              conUbic,
              sols,
              ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: Stack(
                  children: [
                    FlutterMap(
                      mapController: _mapa,
                      options: MapOptions(
                        initialCameraFit: puntos.length > 1
                            ? CameraFit.coordinates(
                                coordinates: puntos,
                                padding: const EdgeInsets.all(60),
                                maxZoom: 15,
                              )
                            : null,
                        initialCenter: puntos.length == 1
                            ? puntos.first
                            : const LatLng(-16.5, -68.13),
                        initialZoom: 13,
                        onTap: (_, _) => setState(() {
                          _sel = null;
                          _selSolicitud = null;
                        }),
                      ),
                      children: [
                        TileLayer(
                          urlTemplate:
                              'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                          userAgentPackageName:
                              'com.losasustadores.laundry_app',
                        ),
                        MarkerLayer(
                          markers: [
                            for (final l in conUbic)
                              if (l.activo || _verInactivas)
                                Marker(
                                  point: LatLng(l.lat, l.lng),
                                  width: 38,
                                  height: 38,
                                  child: GestureDetector(
                                    onTap: () => setState(() {
                                      _sel = l;
                                      _selSolicitud = null;
                                    }),
                                    child: Tooltip(
                                      message: l.nombre,
                                      child: _pin(
                                        l.activo ? _activa : _inactiva,
                                        Icons.local_laundry_service,
                                        _sel?.id == l.id,
                                      ),
                                    ),
                                  ),
                                ),
                            if (_verSolicitudes)
                              for (final s in sols)
                                if (s.lat != 0 || s.lng != 0)
                                  Marker(
                                    point: LatLng(s.lat, s.lng),
                                    width: 38,
                                    height: 38,
                                    child: GestureDetector(
                                      onTap: () => setState(() {
                                        _selSolicitud = s.propietarioUid;
                                        _sel = null;
                                      }),
                                      child: Tooltip(
                                        message: '${s.nombre} (solicitud)',
                                        child: _pin(
                                          _pendiente,
                                          Icons.hourglass_top_rounded,
                                          _selSolicitud == s.propietarioUid,
                                        ),
                                      ),
                                    ),
                                  ),
                          ],
                        ),
                        const RichAttributionWidget(
                          attributions: [
                            TextSourceAttribution('OpenStreetMap contributors'),
                          ],
                        ),
                      ],
                    ),
                    // leyenda
                    Positioned(
                      left: 12,
                      top: 12,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.95),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            for (final (c, t) in [
                              (_activa, 'Activa'),
                              (_inactiva, 'Desactivada'),
                              (_pendiente, 'Solicitud pendiente'),
                            ])
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 2,
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.circle, size: 12, color: c),
                                    const SizedBox(width: 6),
                                    Text(
                                      t,
                                      style: const TextStyle(fontSize: 12),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    if (_sel != null || selSol != null)
                      Positioned(
                        right: 12,
                        bottom: 12,
                        child: SizedBox(
                          width: 320,
                          child: TarjetaMock(
                            child: _sel != null
                                ? Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              _sel!.nombre,
                                              style: Mock.fuerte.copyWith(
                                                fontSize: 16,
                                              ),
                                            ),
                                          ),
                                          PildoraEstado(
                                            _sel!.activo
                                                ? 'Activa'
                                                : 'Desactivada',
                                            color: _sel!.activo
                                                ? Mock.exito
                                                : Mock.grisClaro,
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 4),
                                      Text(_sel!.direccion, style: Mock.sub),
                                      if (_sel!.servicios.isNotEmpty) ...[
                                        const SizedBox(height: 6),
                                        Text(
                                          _sel!.servicios.join(' · '),
                                          style: Mock.sub,
                                        ),
                                      ],
                                      const SizedBox(height: 4),
                                      Text(
                                        'Envío: Bs ${_sel!.costoEnvio.toStringAsFixed(0)}'
                                        '${_sel!.entregaDomicilio ? ' · con delivery' : ' · sin delivery'}',
                                        style: Mock.sub,
                                      ),
                                      const SizedBox(height: 8),
                                      Row(
                                        children: [
                                          const Text('Publicada en el mapa'),
                                          const Spacer(),
                                          Switch(
                                            value: _sel!.activo,
                                            onChanged: (v) async {
                                              await ref
                                                  .read(
                                                    superadminRepositoryProvider,
                                                  )
                                                  .toggleActivoLavanderia(
                                                    _sel!.id,
                                                    v,
                                                  );
                                              setState(() => _sel = null);
                                            },
                                          ),
                                        ],
                                      ),
                                    ],
                                  )
                                : Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              selSol!.nombre,
                                              style: Mock.fuerte.copyWith(
                                                fontSize: 16,
                                              ),
                                            ),
                                          ),
                                          const PildoraEstado(
                                            'Por aprobar',
                                            color: _pendiente,
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 4),
                                      Text(selSol.direccion, style: Mock.sub),
                                      Text(
                                        'Dueño: ${selSol.nombrePropietario}',
                                        style: Mock.sub,
                                      ),
                                      const SizedBox(height: 8),
                                      const Text(
                                        'Revísala en «Lavanderías por aprobar».',
                                        style: Mock.sub,
                                      ),
                                      Align(
                                        alignment: Alignment.centerRight,
                                        child: TextButton(
                                          onPressed: () =>
                                              DefaultTabController.of(context)
                                                  .animateTo(1),
                                          child: const Text('Ir a revisar'),
                                        ),
                                      ),
                                    ],
                                  ),
                          ),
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

  void _irA(LatLng p) => _mapa.move(p, 16);

  /// Mapa con la lista al costado (en pantallas angostas, la lista debajo).
  Widget _conLista(
    BuildContext context,
    List<Lavanderia> lavs,
    List<SolicitudLavanderia> sols,
    Widget mapa,
  ) {
    final q = _buscar.toLowerCase();
    bool coincide(String a, String b) =>
        q.isEmpty || a.toLowerCase().contains(q) || b.toLowerCase().contains(q);
    final lista = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          onChanged: (v) => setState(() => _buscar = v),
          decoration: const InputDecoration(
            isDense: true,
            prefixIcon: Icon(Icons.search),
            hintText: 'Buscar lavandería o zona',
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: ListView(
            children: [
              for (final l in lavs)
                if (coincide(l.nombre, l.direccion))
                  Card(
                    margin: const EdgeInsets.only(bottom: 6),
                    color: _sel?.id == l.id ? Mock.azulSuave : null,
                    child: ListTile(
                      dense: true,
                      leading: Icon(
                        Icons.local_laundry_service,
                        color: l.activo ? _activa : _inactiva,
                      ),
                      title: Text(l.nombre, overflow: TextOverflow.ellipsis),
                      subtitle: Text(
                        l.direccion,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: Switch(
                        value: l.activo,
                        onChanged: (v) => ref
                            .read(superadminRepositoryProvider)
                            .toggleActivoLavanderia(l.id, v),
                      ),
                      onTap: () {
                        setState(() {
                          _sel = l;
                          _selSolicitud = null;
                        });
                        _irA(LatLng(l.lat, l.lng));
                      },
                    ),
                  ),
              if (sols.isNotEmpty) ...[
                const Padding(
                  padding: EdgeInsets.fromLTRB(4, 10, 4, 6),
                  child: Text('Solicitudes por aprobar', style: Mock.seccion),
                ),
                for (final s in sols)
                  if (coincide(s.nombre, s.direccion))
                    Card(
                      margin: const EdgeInsets.only(bottom: 6),
                      color: _selSolicitud == s.propietarioUid
                          ? Mock.naranjaSuave
                          : null,
                      child: ListTile(
                        dense: true,
                        leading: const Icon(
                          Icons.hourglass_top_rounded,
                          color: _pendiente,
                        ),
                        title: Text(s.nombre, overflow: TextOverflow.ellipsis),
                        subtitle: Text(
                          s.direccion,
                          overflow: TextOverflow.ellipsis,
                        ),
                        onTap: () {
                          setState(() {
                            _selSolicitud = s.propietarioUid;
                            _sel = null;
                            _verSolicitudes = true;
                          });
                          _irA(LatLng(s.lat, s.lng));
                        },
                      ),
                    ),
              ],
            ],
          ),
        ),
      ],
    );
    final ancho = MediaQuery.sizeOf(context).width >= 900;
    return ancho
        ? Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(width: 340, child: lista),
              const SizedBox(width: 14),
              Expanded(child: mapa),
            ],
          )
        : Column(
            children: [
              Expanded(flex: 3, child: mapa),
              const SizedBox(height: 10),
              Expanded(flex: 2, child: lista),
            ],
          );
  }
}

class _TabRepartidores extends ConsumerWidget {
  const _TabRepartidores();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final usuariosAsync = ref.watch(todosLosUsuariosProvider);

    return usuariosAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('Error: $e')),
      data: (usuarios) {
        final repartidores = usuarios
            .where((u) => u.role == UserRole.repartidor)
            .toList();
        if (repartidores.isEmpty) {
          return const Center(
            child: Text(
              'No hay repartidores todavía.',
              style: TextStyle(color: Colors.black54),
            ),
          );
        }
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            for (final r in repartidores)
              Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  title: Text(r.nombre),
                  subtitle: Text('${r.email} · ${r.telefono}'),
                  trailing: Switch(
                    value: r.activo,
                    onChanged: (v) => ref
                        .read(superadminRepositoryProvider)
                        .toggleActivoUsuario(r.uid, v),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _TabPedidos extends ConsumerWidget {
  const _TabPedidos();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pedidosAsync = ref.watch(pedidosRecientesProvider);

    return pedidosAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('Error: $e')),
      data: (pedidos) => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Últimos 50 pedidos',
            style: TextStyle(color: Colors.black54, fontSize: 12),
          ),
          const SizedBox(height: 8),
          for (final p in pedidos)
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                title: Text(p.lavanderiaNombre),
                subtitle: Text(
                  '${p.estado.label} · Bs ${p.costoTotal.toStringAsFixed(0)}',
                ),
                trailing: Text(
                  p.id.length > 6 ? p.id.substring(0, 6) : p.id,
                  style: const TextStyle(fontSize: 11, color: Colors.black38),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _TabSoporte extends ConsumerWidget {
  const _TabSoporte();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ticketsAsync = ref.watch(ticketsAbiertosProvider);

    return ticketsAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('Error: $e')),
      data: (tickets) {
        if (tickets.isEmpty) {
          return const Center(
            child: Text(
              'No hay tickets de soporte.',
              style: TextStyle(color: Colors.black54),
            ),
          );
        }
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            for (final t in tickets)
              Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              t.asunto,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                              ),
                            ),
                          ),
                          Chip(
                            label: Text(
                              t.estado == EstadoTicket.abierto
                                  ? 'Abierto'
                                  : 'Resuelto',
                            ),
                            backgroundColor: t.estado == EstadoTicket.abierto
                                ? Colors.orange.withValues(alpha: 0.15)
                                : Colors.green.withValues(alpha: 0.15),
                            labelStyle: TextStyle(
                              color: t.estado == EstadoTicket.abierto
                                  ? Colors.orange.shade800
                                  : Colors.green.shade800,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        [
                          t.autorNombre,
                          if (t.rolAutor.isNotEmpty) t.rolAutor,
                          if (t.lavanderiaNombre.isNotEmpty) t.lavanderiaNombre,
                          if (t.categoria.isNotEmpty) t.categoria,
                        ].join(' · '),
                        style: const TextStyle(
                          color: Colors.black54,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(t.mensaje),
                      if (t.fotoBase64.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        InkWell(
                          onTap: () => showDialog<void>(
                            context: context,
                            builder: (c) => Dialog(
                              child: InteractiveViewer(
                                child: Image.memory(base64Decode(t.fotoBase64)),
                              ),
                            ),
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: Image.memory(
                              base64Decode(t.fotoBase64),
                              height: 120,
                              fit: BoxFit.cover,
                            ),
                          ),
                        ),
                      ],
                      if (t.respuesta.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(
                          'Respuesta: ${t.respuesta}',
                          style: TextStyle(color: Colors.green.shade800),
                        ),
                      ],
                      if (t.estado == EstadoTicket.abierto) ...[
                        const SizedBox(height: 12),
                        Align(
                          alignment: Alignment.centerRight,
                          child: OutlinedButton(
                            onPressed: () async {
                              final ctrl = TextEditingController();
                              final ok = await showDialog<bool>(
                                context: context,
                                builder: (c) => AlertDialog(
                                  insetPadding: const EdgeInsets.all(20),
                                  title: Text('Responder: ${t.asunto}'),
                                  content: SizedBox(
                                    width: 680,
                                    child: SingleChildScrollView(
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            '${t.autorNombre.isEmpty ? 'Usuario' : t.autorNombre}'
                                            '${t.lavanderiaNombre.isEmpty ? '' : ' · ${t.lavanderiaNombre}'} escribió:',
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                          const SizedBox(height: 6),
                                          Container(
                                            width: double.infinity,
                                            constraints: const BoxConstraints(
                                              maxHeight: 180,
                                            ),
                                            padding: const EdgeInsets.all(12),
                                            decoration: BoxDecoration(
                                              color: const Color(0xFFF2F5FA),
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                            ),
                                            child: SingleChildScrollView(
                                              child: SelectableText(t.mensaje),
                                            ),
                                          ),
                                          const SizedBox(height: 16),
                                          TextField(
                                            controller: ctrl,
                                            autofocus: true,
                                            minLines: 8,
                                            maxLines: 16,
                                            maxLength: 2000,
                                            decoration: const InputDecoration(
                                              labelText: 'Respuesta (la verá quien lo abrió)',
                                              alignLabelWithHint: true,
                                              border: OutlineInputBorder(),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  actions: [
                                    TextButton(
                                      onPressed: () => Navigator.pop(c, false),
                                      child: const Text('Cancelar'),
                                    ),
                                    FilledButton(
                                      onPressed: () {
                                        if (ctrl.text.trim().isEmpty) return;
                                        Navigator.pop(c, true);
                                      },
                                      child: const Text('Enviar respuesta'),
                                    ),
                                  ],
                                ),
                              );
                              if (ok != true) return;
                              await ref
                                  .read(soporteRepositoryProvider)
                                  .marcarResuelto(
                                    t.id,
                                    respuesta: ctrl.text.trim(),
                                  );
                            },
                            child: const Text('Responder y resolver'),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// RF-51 «Ver métricas de la plataforma», con filtro por período: cuenta lo
/// creado desde el inicio del período (usuarios y lavanderías por su fecha de
/// alta, pedidos por `creadoEn`). Usuarios y lavanderías salen de las mismas
/// lecturas que usan las otras pestañas; los pedidos se cuentan en Firestore.
class _TabMetricas extends ConsumerStatefulWidget {
  const _TabMetricas();

  @override
  ConsumerState<_TabMetricas> createState() => _TabMetricasState();
}

class _TabMetricasState extends ConsumerState<_TabMetricas> {
  PeriodoMetricas _periodo = PeriodoMetricas.todo;

  @override
  Widget build(BuildContext context) {
    final usuariosAsync = ref.watch(usuariosConAltaProvider);
    final lavanderiasAsync = ref.watch(lavanderiasConAltaProvider);
    final pedidosAsync = ref.watch(pedidosEnPeriodoProvider(_periodo));
    final todo = _periodo == PeriodoMetricas.todo;

    final filtro = Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      child: Wrap(
        spacing: 8,
        runSpacing: 6,
        children: [
          for (final p in PeriodoMetricas.values)
            ChoiceChip(
              label: Text(p.etiqueta),
              selected: _periodo == p,
              onSelected: (_) => setState(() => _periodo = p),
            ),
        ],
      ),
    );

    if (usuariosAsync.isLoading || lavanderiasAsync.isLoading) {
      return Column(
        children: [
          filtro,
          const Expanded(child: Center(child: CircularProgressIndicator())),
        ],
      );
    }
    final error = usuariosAsync.error ?? lavanderiasAsync.error;
    if (error != null) {
      return Column(
        children: [
          filtro,
          Expanded(child: Center(child: Text('Error: $error'))),
        ],
      );
    }

    final ahora = DateTime.now();
    final usuarios = usuariosAsync.value ?? const [];
    final lavanderias = lavanderiasAsync.value ?? const [];
    final usuariosPeriodo = usuarios
        .where((u) => _periodo.incluye(u.alta, ahora))
        .toList();
    final lavanderiasPeriodo = lavanderias
        .where((l) => _periodo.incluye(l.alta, ahora))
        .length;
    final repartidores = usuariosPeriodo
        .where((u) => u.dato.role == UserRole.repartidor && u.dato.activo)
        .length;
    final sinFecha =
        usuarios.where((u) => u.alta == null).length +
        lavanderias.where((l) => l.alta == null).length;

    return ListView(
      children: [
        filtro,
        GridView.count(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          crossAxisCount: 2,
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 1.4,
          children: [
            _TarjetaMetrica(
              titulo: todo ? 'Usuarios' : 'Usuarios nuevos',
              valor: usuariosPeriodo.length,
            ),
            _TarjetaMetrica(
              titulo: todo ? 'Lavanderías' : 'Lavanderías nuevas',
              valor: lavanderiasPeriodo,
            ),
            _TarjetaMetrica(
              titulo: todo ? 'Pedidos totales' : 'Pedidos del período',
              valor: pedidosAsync.valueOrNull,
              error: pedidosAsync.hasError,
            ),
            _TarjetaMetrica(
              titulo: todo
                  ? 'Repartidores activos'
                  : 'Repartidores activos nuevos',
              valor: repartidores,
            ),
          ],
        ),
        if (!todo && sinFecha > 0)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Text(
              '$sinFecha registros antiguos no tienen fecha de alta: solo se '
              'cuentan en «Todo».',
              style: const TextStyle(
                color: Colors.black45,
                fontSize: 12,
                fontStyle: FontStyle.italic,
              ),
            ),
          ),
      ],
    );
  }
}

class _TarjetaMetrica extends StatelessWidget {
  final String titulo;

  /// null mientras se cuenta.
  final int? valor;
  final bool error;
  const _TarjetaMetrica({
    required this.titulo,
    required this.valor,
    this.error = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFEFF6F6),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            error ? '—' : (valor == null ? '…' : '$valor'),
            style: TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w800,
              color: AppTheme.primary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            titulo,
            style: const TextStyle(fontSize: 12, color: Colors.black54),
          ),
        ],
      ),
    );
  }
}
