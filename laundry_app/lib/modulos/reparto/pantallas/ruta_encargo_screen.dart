import 'dart:async';

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../../../core/routing/rutas.dart';
import '../../../core/contrato/datos/lavanderia_repository.dart';
import '../../../core/contrato/modelos/pedido.dart';
import '../../../core/widgets/dashboard_widgets.dart';
import '../../../core/widgets/ui_mock.dart';
import '../../../core/contrato/datos/pedido_repository.dart';
import '../datos/repartidor_repository.dart';

const _naranja = Color(0xFFF57C00); // hacia la casa del cliente (recoger)
const _azul = Color(0xFF1565C0); // hacia la lavandería
const _verde = Color(0xFF2E7D32); // de vuelta al cliente (entregar)

/// Un tramo del recorrido que el repartidor tiene por delante.
class _Tramo {
  final String titulo;
  final Color color;
  final TramoRuta ruta;
  const _Tramo(this.titulo, this.color, this.ruta);
}

class _Plan {
  final LatLng yo;
  final LatLng cliente;
  final LatLng lavanderia;
  final List<_Tramo> tramos;
  final String ahora; // qué hacer ya mismo
  const _Plan(this.yo, this.cliente, this.lavanderia, this.tramos, this.ahora);
}

Future<LatLng> _ubicacionRepartidor() async {
  if (!await Geolocator.isLocationServiceEnabled()) {
    throw 'Activa la ubicación (GPS) para ver tu ruta';
  }
  var permiso = await Geolocator.checkPermission();
  if (permiso == LocationPermission.denied) {
    permiso = await Geolocator.requestPermission();
  }
  if (permiso == LocationPermission.denied ||
      permiso == LocationPermission.deniedForever) {
    throw 'Necesitamos permiso de ubicación para calcular tu ruta';
  }
  final pos = await Geolocator.getCurrentPosition(
    locationSettings: const LocationSettings(accuracy: LocationAccuracy.high),
  );
  return LatLng(pos.latitude, pos.longitude);
}

/// Mapa del encargo: dónde estás tú, a dónde tienes que ir ahora y dónde se
/// entrega. Sirve para decidir un encargo disponible (devuelve `true` si lo
/// aceptas) y para seguir uno en curso según su etapa.
class RutaEncargoScreen extends ConsumerStatefulWidget {
  final Pedido pedido;
  final bool enCurso;
  const RutaEncargoScreen({
    super.key,
    required this.pedido,
    this.enCurso = false,
  });

  @override
  ConsumerState<RutaEncargoScreen> createState() => _RutaEncargoScreenState();
}

class _RutaEncargoScreenState extends ConsumerState<RutaEncargoScreen> {
  Future<_Plan>? _futuro;
  LatLng? _yoEnVivo;
  StreamSubscription<Position>? _gps;

  /// En curso se escucha el pedido en vivo para que la etapa avance aquí.
  Pedido? _vivo;
  EtapaReparto? _etapaCargada;
  bool _trabajando = false;
  Pedido get p => _vivo ?? widget.pedido;

  @override
  void initState() {
    super.initState();
    // el marcador "tú" se mueve mientras miras el mapa
    _gps =
        Geolocator.getPositionStream(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
            distanceFilter: 10,
          ),
        ).listen(
          (pos) =>
              setState(() => _yoEnVivo = LatLng(pos.latitude, pos.longitude)),
          onError: (_) {},
        );
  }

  @override
  void dispose() {
    _gps?.cancel();
    super.dispose();
  }

  Future<_Plan> _cargar(double lavLat, double lavLng) async {
    if (p.recojoLat == null || p.recojoLng == null) {
      throw 'Este pedido no trae la ubicación exacta del cliente';
    }
    final cliente = LatLng(p.recojoLat!, p.recojoLng!);
    final lav = LatLng(lavLat, lavLng);
    final yo = await _ubicacionRepartidor();
    final etapa = widget.enCurso ? p.etapaReparto : EtapaReparto.aceptado;
    _etapaCargada = etapa;
    Future<_Tramo> t(String titulo, Color c, LatLng a, LatLng b) async =>
        _Tramo(titulo, c, await calcularTramo(a, b));

    final (tramos, ahora) = switch (etapa) {
      EtapaReparto.aceptado => (
        await Future.wait([
          t('Tú → casa del cliente (recoger)', _naranja, yo, cliente),
          t('Casa del cliente → lavandería', _azul, cliente, lav),
        ]),
        'Ve a la casa del cliente a recoger la ropa',
      ),
      EtapaReparto.recogido => (
        [await t('Tú → lavandería (dejar la ropa)', _azul, yo, lav)],
        'Lleva la ropa a la lavandería',
      ),
      EtapaReparto.enLavanderia => (
        await Future.wait([
          t('Tú → lavandería (recoger limpia)', _azul, yo, lav),
          t('Lavandería → casa del cliente', _verde, lav, cliente),
        ]),
        p.estado == EstadoPedido.listo
            ? 'La ropa está lista: recógela en la lavandería'
            : 'La lavandería está lavando; te avisamos cuando esté lista',
      ),
      EtapaReparto.devolviendo => (
        [await t('Tú → casa del cliente (entregar)', _verde, yo, cliente)],
        'Entrega la ropa limpia al cliente',
      ),
      EtapaReparto.completada => (<_Tramo>[], 'Entrega completada'),
    };
    return _Plan(yo, cliente, lav, tramos, ahora);
  }

  Future<void> _ejecutar(Future<void> Function() accion) async {
    setState(() => _trabajando = true);
    try {
      await accion();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('No se pudo actualizar: $e')));
      }
    } finally {
      if (mounted) setState(() => _trabajando = false);
    }
  }

  Future<void> _entregarConFoto() async {
    final foto = await ImagePicker().pickImage(
      source: ImageSource.camera,
      maxWidth: 800,
      imageQuality: 50,
    );
    if (foto == null) return;
    final bytes = await foto.readAsBytes();
    if (bytes.length > 300 * 1024) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('La foto pesa demasiado, toma otra más simple.'),
          ),
        );
      }
      return;
    }
    await _ejecutar(
      () => ref
          .read(repartidorRepositoryProvider)
          .completarEntrega(p.id, base64Encode(bytes)),
    );
    if (mounted) Navigator.maybePop(context);
  }

  Future<void> _navegar(LatLng destino) => launchUrl(
    Uri.parse(
      'https://www.google.com/maps/dir/?api=1&destination=${destino.latitude},${destino.longitude}&travelmode=driving',
    ),
    mode: LaunchMode.externalApplication,
  );

  @override
  Widget build(BuildContext context) {
    if (widget.enCurso) {
      _vivo = ref.watch(pedidoPorIdProvider(widget.pedido.id)).valueOrNull;
    }
    final lavAsync = ref.watch(lavanderiaPorIdProvider(p.lavanderiaId));
    final lav = lavAsync.valueOrNull;
    // Si la etapa avanzó, se recalcula la ruta del nuevo tramo.
    if (widget.enCurso &&
        _etapaCargada != null &&
        _etapaCargada != p.etapaReparto) {
      _futuro = null;
    }
    if (lav != null) _futuro ??= _cargar(lav.lat, lav.lng);

    return Scaffold(
      appBar: BarraMock(
        titulo:
            '${widget.enCurso ? 'Tu entrega' : 'Encargo'} · ${codigoDePedido(p.id)}',
      ),
      body: _futuro == null
          ? Center(
              child: lavAsync.hasError
                  ? const Text('No se pudo cargar la lavandería')
                  : const CircularProgressIndicator(),
            )
          : FutureBuilder<_Plan>(
              future: _futuro,
              builder: (context, snap) {
                if (snap.connectionState != ConnectionState.done) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snap.hasError) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text('${snap.error}', textAlign: TextAlign.center),
                    ),
                  );
                }
                return _contenido(snap.data!);
              },
            ),
    );
  }

  Widget _contenido(_Plan d) {
    final yo = _yoEnVivo ?? d.yo;
    final todos = [
      yo,
      d.cliente,
      d.lavanderia,
      for (final t in d.tramos) ...t.ruta.puntos,
    ];
    final km = d.tramos.fold(0.0, (a, t) => a + t.ruta.km);
    final min = d.tramos.fold(0.0, (a, t) => a + t.ruta.minutos);
    final aprox = d.tramos.any((t) => t.ruta.aproximado);
    final etapa = widget.enCurso ? p.etapaReparto : EtapaReparto.aceptado;
    final indice = etapa.index.clamp(0, 3);
    const nombres = [
      'Recoger ropa',
      'Llevar a la lavandería',
      'Traer ropa limpia',
      'Entregar ropa limpia',
    ];
    final ultima = etapa == EtapaReparto.devolviendo;
    final repo = ref.read(repartidorRepositoryProvider);

    String? textoBoton;
    VoidCallback? accion;
    LatLng? destino;
    String? espera;
    switch (etapa) {
      case EtapaReparto.aceptado:
        textoBoton = 'Ya recogí la ropa';
        accion = () =>
            _ejecutar(() => repo.avanzarEtapa(p.id, EtapaReparto.recogido));
        destino = d.cliente;
      case EtapaReparto.recogido:
        textoBoton = 'Dejé la ropa en la lavandería';
        accion = () =>
            _ejecutar(() => repo.avanzarEtapa(p.id, EtapaReparto.enLavanderia));
        destino = d.lavanderia;
      case EtapaReparto.enLavanderia:
        destino = d.lavanderia;
        if (p.estado == EstadoPedido.listo) {
          textoBoton = 'Recogí la ropa limpia';
          accion = () => _ejecutar(
            () => repo.avanzarEtapa(p.id, EtapaReparto.devolviendo),
          );
        } else {
          espera =
              'Esperando a que la lavandería termine (${p.estado.label}). Te avisaremos cuando esté lista.';
        }
      case EtapaReparto.devolviendo:
        textoBoton = 'Entrega completada';
        accion = _entregarConFoto;
        destino = d.cliente;
      case EtapaReparto.completada:
        break;
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(22),
          child: SizedBox(
            height: ultima ? 170 : 260,
            child: Stack(
              children: [
                FlutterMap(
                  options: MapOptions(
                    initialCameraFit: CameraFit.coordinates(
                      coordinates: todos,
                      padding: const EdgeInsets.all(40),
                    ),
                  ),
                  children: [
                    TileLayer(
                      urlTemplate:
                          'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName: 'com.losasustadores.laundry_app',
                    ),
                    PolylineLayer(
                      polylines: [
                        for (final t in d.tramos.reversed)
                          Polyline(
                            points: t.ruta.puntos,
                            strokeWidth: 5,
                            color: t.color,
                            borderStrokeWidth: 2,
                            borderColor: Colors.white,
                          ),
                      ],
                    ),
                    MarkerLayer(
                      markers: [
                        _marcador(
                          d.cliente,
                          Icons.home_rounded,
                          Mock.verde,
                          'Cliente',
                        ),
                        _marcador(
                          d.lavanderia,
                          Icons.local_laundry_service,
                          Mock.tinta,
                          'Lavandería',
                        ),
                        _marcador(
                          yo,
                          Icons.navigation_rounded,
                          Mock.azul,
                          'Tú',
                        ),
                      ],
                    ),
                  ],
                ),
                if (d.tramos.isNotEmpty)
                  Positioned(
                    left: 12,
                    top: 12,
                    child: PildoraEstado(
                      '${min.round()} min · ${km.toStringAsFixed(1)} km${aprox ? ' aprox.' : ''}',
                      icono: Icons.schedule_rounded,
                      fondo: Colors.white,
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Text(
              'Etapa ${indice + 1} de 4',
              style: TextStyle(
                color: ultima ? Mock.verde : Mock.azul,
                fontWeight: FontWeight.w700,
                fontSize: 13.5,
              ),
            ),
            const Spacer(),
            Text(nombres[indice], style: Mock.sub.copyWith(fontSize: 13)),
          ],
        ),
        const SizedBox(height: 8),
        EtapasMock(
          total: 4,
          hechas: indice + 1,
          color: ultima ? Mock.verde : Mock.azul,
        ),
        const SizedBox(height: 12),
        if (ultima && widget.enCurso)
          TarjetaMock(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text('Foto comprobante', style: Mock.fuerte),
                    ),
                    PildoraEstado(
                      'Obligatoria',
                      color: Mock.rojo,
                      punto: false,
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Container(
                  height: 110,
                  decoration: BoxDecoration(
                    color: const Color(0xFF0B1B30),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  alignment: Alignment.center,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.photo_camera_outlined,
                        color: Colors.white70,
                        size: 32,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Foto de la ropa entregada · ${codigoDePedido(p.id)}',
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Al tocar «Entrega completada» se abre la cámara; sin foto no se cierra la entrega.',
                  style: Mock.sub,
                ),
              ],
            ),
          )
        else
          TarjetaMock(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(d.ahora, style: Mock.fuerte.copyWith(fontSize: 16)),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Iniciales(p.clienteNombre, tam: 42),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(p.clienteNombre, style: Mock.fuerte),
                          Text(
                            p.direccionRecojo.isEmpty
                                ? 'Sin dirección escrita'
                                : p.direccionRecojo,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: Mock.sub,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  '${p.totalPrendas} prendas · ${resumenCarga(p.prendas, p.resumenRopaRegular)}',
                  style: Mock.sub,
                ),
                if (destino != null) ...[
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: () => _navegar(destino!),
                      icon: const Icon(Icons.near_me_outlined),
                      label: const Text('Maps'),
                      style: FilledButton.styleFrom(
                        backgroundColor: Mock.azulSuave,
                        foregroundColor: Mock.azul,
                        padding: const EdgeInsets.symmetric(vertical: 13),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        if (espera != null) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Mock.naranjaSuave,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(espera, style: const TextStyle(fontSize: 13)),
          ),
        ],
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          decoration: BoxDecoration(
            color: Mock.verdeSuave,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Ganas por este encargo',
                      style: TextStyle(color: Mock.verde, fontSize: 12.5),
                    ),
                    Text(
                      'Bs ${p.costoEnvio.toStringAsFixed(2)}',
                      style: const TextStyle(
                        color: Mock.tinta,
                        fontWeight: FontWeight.w800,
                        fontSize: 20,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.account_balance_wallet_outlined,
                color: Mock.verde,
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        if (!widget.enCurso) ...[
          FilledButton.icon(
            onPressed: () => Navigator.pop(context, true),
            icon: const Icon(Icons.check_rounded),
            label: const Text('Aceptar encargo'),
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 16),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            style: TextButton.styleFrom(foregroundColor: Mock.rojo),
            child: const Text('No me conviene este encargo'),
          ),
        ] else if (textoBoton != null)
          FilledButton.icon(
            onPressed: _trabajando ? null : accion,
            icon: _trabajando
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : Icon(
                    ultima ? Icons.photo_camera_outlined : Icons.check_rounded,
                  ),
            label: Text(textoBoton),
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 16),
            ),
          ),
      ],
    );
  }

  Marker _marcador(LatLng punto, IconData icono, Color color, String nombre) =>
      Marker(
        point: punto,
        width: 84,
        height: 64,
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 2.5),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.3),
                    blurRadius: 6,
                  ),
                ],
              ),
              child: Icon(icono, color: Colors.white, size: 20),
            ),
            Container(
              margin: const EdgeInsets.only(top: 2),
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                nombre,
                style: const TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      );
}
