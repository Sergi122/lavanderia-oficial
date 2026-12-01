import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/contrato/modelos/pedido.dart';
import '../../../core/contrato/datos/lavanderia_repository.dart';
import '../../../core/contrato/datos/pedido_repository.dart';
import '../../../core/routing/rutas.dart';
import '../../../core/marcos/navegacion_cliente.dart';
import '../../../core/widgets/ui_mock.dart';
import '../widgets/calificar_pedido.dart';

/// Recorrido por calles del tramo actual (repartidor → destino). La clave va
/// redondeada para no recalcular con cada pequeño movimiento del repartidor.
final _recorridoProvider =
    FutureProvider.family<List<LatLng>, (double, double, double, double)>((
      ref,
      t,
    ) async {
      final tramo = await calcularTramo(LatLng(t.$1, t.$2), LatLng(t.$3, t.$4));
      return tramo.puntos;
    });

double _r3(double v) => (v * 1000).round() / 1000;

/// Seguimiento en vivo: dónde va el repartidor, en qué paso está y, al final,
/// la foto de comprobante de la entrega.
class SeguimientoPedidoScreen extends ConsumerWidget {
  final String pedidoId;
  const SeguimientoPedidoScreen({super.key, required this.pedidoId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pedido = ref.watch(pedidoPorIdProvider(pedidoId)).valueOrNull;
    final lav = pedido == null
        ? null
        : ref.watch(lavanderiaPorIdProvider(pedido.lavanderiaId)).valueOrNull;

    final codigo = codigoDePedido(pedidoId);
    final tel = pedido?.repartidorTelefono ?? '';
    return Scaffold(
      appBar: BarraMock(
        titulo: 'Tu pedido $codigo',
        accion: tel.isEmpty
            ? null
            : BotonCirculo(
                icono: Icons.call_outlined,
                tooltip: 'Llamar al repartidor',
                onTap: () => launchUrl(Uri.parse('tel:$tel')),
              ),
      ),
      bottomNavigationBar: const NavegacionCliente(actual: 1),
      body: pedido == null
          ? const Center(child: CircularProgressIndicator())
          : _contenido(context, pedido, lav?.lat, lav?.lng),
    );
  }

  Widget _contenido(
    BuildContext context,
    Pedido p,
    double? lavLat,
    double? lavLng,
  ) {
    final puntos = <LatLng>[
      if (p.recojoLat != null) LatLng(p.recojoLat!, p.recojoLng!),
      if (lavLat != null) LatLng(lavLat, lavLng!),
      if (p.repartidorLat != null) LatLng(p.repartidorLat!, p.repartidorLng!),
    ];
    final tieneRepartidor = p.repartidorUid != null;
    final hace = p.repartidorActualizadoEn == null
        ? null
        : DateTime.now().difference(p.repartidorActualizadoEn!).inMinutes;
    final enRuta =
        p.necesitaRepartidor &&
        tieneRepartidor &&
        !p.entregaCompletada &&
        p.etapaReparto != EtapaReparto.enLavanderia &&
        p.etapaReparto != EtapaReparto.completada;

    // Destino del tramo actual: la casa al recoger o devolver; la lavandería
    // cuando lleva la ropa sucia.
    final casa = p.recojoLat == null
        ? null
        : LatLng(p.recojoLat!, p.recojoLng!);
    final local = lavLat == null ? null : LatLng(lavLat, lavLng!);
    final destino = switch (p.etapaReparto) {
      EtapaReparto.recogido => local,
      _ => casa,
    };

    Marker marcador(LatLng pt, IconData i, Color c) => Marker(
      point: pt,
      width: 40,
      height: 40,
      child: Icon(i, color: c, size: 34),
    );

    final pasos = _pasos(p);
    final titulo = p.entregaCompletada || p.estado == EstadoPedido.entregado
        ? '¡Tu ropa ya está en casa!'
        : p.necesitaRepartidor && !tieneRepartidor
        ? 'Buscando repartidor…'
        : p.necesitaRepartidor && p.etapaReparto != EtapaReparto.enLavanderia
        ? p.etapaReparto.label
        : switch (p.estado) {
            EstadoPedido.recibido => 'Tu ropa llegó a la lavandería',
            EstadoPedido.enProceso => 'Estamos lavando y secando tu ropa',
            EstadoPedido.listo =>
              p.necesitaRepartidor
                  ? 'Lista, esperando al repartidor'
                  : 'Tu ropa está lista para recoger',
            EstadoPedido.entregado => 'Entregado',
          };

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
      children: [
        if (enRuta && puntos.isNotEmpty) ...[
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: SizedBox(
              height: 170,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: FlutterMap(
                      options: MapOptions(
                        initialCameraFit: puntos.length == 1
                            ? null
                            : CameraFit.coordinates(
                                coordinates: puntos,
                                padding: const EdgeInsets.all(44),
                              ),
                        initialCenter: puntos.first,
                        initialZoom: 15,
                      ),
                      children: [
                        TileLayer(
                          urlTemplate:
                              'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                          userAgentPackageName:
                              'com.losasustadores.laundry_app',
                        ),
                        if (destino != null && p.repartidorLat != null)
                          Consumer(
                            builder: (context, ref, _) {
                              final recorrido = ref
                                  .watch(
                                    _recorridoProvider((
                                      _r3(p.repartidorLat!),
                                      _r3(p.repartidorLng!),
                                      _r3(destino.latitude),
                                      _r3(destino.longitude),
                                    )),
                                  )
                                  .valueOrNull;
                              if (recorrido == null || recorrido.length < 2) {
                                return const SizedBox.shrink();
                              }
                              return PolylineLayer(
                                polylines: [
                                  Polyline(
                                    points: recorrido,
                                    strokeWidth: 4,
                                    color: AppTheme.primary,
                                  ),
                                ],
                              );
                            },
                          ),
                        MarkerLayer(
                          markers: [
                            if (p.recojoLat != null)
                              marcador(
                                LatLng(p.recojoLat!, p.recojoLng!),
                                Icons.home,
                                Colors.orange,
                              ),
                            if (lavLat != null)
                              marcador(
                                LatLng(lavLat, lavLng!),
                                Icons.local_laundry_service,
                                Colors.blue,
                              ),
                            if (p.repartidorLat != null)
                              marcador(
                                LatLng(p.repartidorLat!, p.repartidorLng!),
                                Icons.two_wheeler,
                                Colors.black87,
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Positioned(
                    left: 12,
                    top: 12,
                    child: PildoraEstado(
                      hace == null
                          ? 'Repartidor en camino'
                          : 'Ubicación hace ${hace < 1 ? 'instantes' : '$hace min'}',
                      icono: Icons.schedule_rounded,
                      fondo: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
        ],
        Text(titulo, style: Mock.fuerte.copyWith(fontSize: 16)),
        Text(p.lavanderiaNombre, style: Mock.sub),
        if (!tieneRepartidor &&
            p.necesitaRepartidor &&
            p.sinRepartidorPreocupante)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              'Llevamos ${p.minutosSinRepartidor} min sin repartidor. Seguimos avisando a '
              'los repartidores; si prefieres, puedes llevar tu ropa tú mismo.',
              style: const TextStyle(color: Colors.deepOrange, fontSize: 13),
            ),
          ),
        const SizedBox(height: 12),
        _LineaDeTiempo(pasos: pasos),
        if (puedeCalificar(p) || p.calificacionLavanderia != null) ...[
          const SizedBox(height: 14),
          _Calificar(pedido: p),
        ],
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (tieneRepartidor && p.repartidorNombre.isNotEmpty) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  Icon(Icons.two_wheeler, color: AppTheme.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '${p.repartidorNombre}'
                      '${hace != null ? ' · ubicación hace ${hace < 1 ? 'instantes' : '$hace min'}' : ''}',
                    ),
                  ),
                  if (p.repartidorTelefono.isNotEmpty)
                    IconButton.filledTonal(
                      onPressed: () =>
                          launchUrl(Uri.parse('tel:${p.repartidorTelefono}')),
                      icon: const Icon(Icons.call),
                      tooltip: 'Llamar al repartidor',
                    ),
                ],
              ),
            ],
            if (p.tieneComprobante) ...[
              const SizedBox(height: 12),
              const Text(
                'Comprobante de entrega',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              Consumer(
                builder: (context, ref, _) {
                  final foto = ref.watch(comprobanteEntregaProvider(p.id));
                  return foto.when(
                    loading: () => const SizedBox(
                      height: 180,
                      child: Center(child: CircularProgressIndicator()),
                    ),
                    error: (_, _) => const Text('No se pudo cargar la foto'),
                    data: (b64) => b64 == null
                        ? const SizedBox.shrink()
                        : ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Image.memory(
                              base64Decode(b64),
                              height: 180,
                              width: double.infinity,
                              fit: BoxFit.cover,
                            ),
                          ),
                  );
                },
              ),
            ],
          ],
        ),
      ],
    );
  }
}

class _Paso {
  final String titulo;
  final IconData icono;
  final bool hecho;
  final bool actual;
  const _Paso(
    this.titulo,
    this.icono, {
    this.hecho = false,
    this.actual = false,
  });
}

List<_Paso> _pasos(Pedido p) {
  final etapa = p.etapaReparto.index;
  final est = p.estado.index;
  final cerrado = p.estado == EstadoPedido.entregado || p.entregaCompletada;
  // Posición actual dentro de la lista de pasos.
  late final List<(String, IconData)> base;
  late final int actual;
  if (p.necesitaRepartidor) {
    base = [
      ('Repartidor asignado', Icons.person_pin_circle_outlined),
      ('Ropa recogida en tu casa', Icons.shopping_bag_outlined),
      ('Recibida en la lavandería', Icons.storefront_outlined),
      ('Lavando y secando', Icons.local_laundry_service_outlined),
      ('Lista, vuelve a tu casa', Icons.two_wheeler),
      ('Entregada', Icons.home_outlined),
    ];
    if (cerrado) {
      actual = 5;
    } else if (p.repartidorUid == null) {
      actual = -1;
    } else if (etapa == EtapaReparto.aceptado.index) {
      actual = 0;
    } else if (etapa == EtapaReparto.recogido.index) {
      actual = 1;
    } else if (etapa == EtapaReparto.enLavanderia.index) {
      actual = est == EstadoPedido.recibido.index
          ? 2
          : est == EstadoPedido.enProceso.index
          ? 3
          : 4;
    } else {
      actual = 4;
    }
  } else {
    base = [
      ('Recibida', Icons.storefront_outlined),
      ('Lavando y secando', Icons.local_laundry_service_outlined),
      ('Lista para recoger', Icons.check_circle_outline),
      ('Entregada', Icons.home_outlined),
    ];
    actual = est;
  }
  return [
    for (var i = 0; i < base.length; i++)
      _Paso(
        base[i].$1,
        base[i].$2,
        hecho:
            i < actual ||
            (cerrado && i == base.length - 1) ||
            (cerrado && i <= actual),
        actual: !cerrado && i == actual,
      ),
  ];
}

class _LineaDeTiempo extends StatelessWidget {
  final List<_Paso> pasos;
  const _LineaDeTiempo({required this.pasos});

  @override
  Widget build(BuildContext context) {
    return TarjetaMock(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
      child: Column(
        children: [
          for (var i = 0; i < pasos.length; i++)
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    width: 24,
                    child: Column(
                      children: [
                        _Punto(paso: pasos[i]),
                        if (i < pasos.length - 1)
                          Expanded(
                            child: Container(
                              width: 2,
                              color: pasos[i].hecho ? Mock.verde : Mock.borde,
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 2, bottom: 16),
                      child: Text(
                        pasos[i].titulo,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: pasos[i].actual
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: pasos[i].actual
                              ? Mock.azul
                              : pasos[i].hecho
                              ? Mock.tinta
                              : Mock.grisClaro,
                        ),
                      ),
                    ),
                  ),
                  if (pasos[i].actual)
                    const Padding(
                      padding: EdgeInsets.only(top: 3),
                      child: Text('ahora', style: Mock.sub),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _Punto extends StatelessWidget {
  final _Paso paso;
  const _Punto({required this.paso});

  @override
  Widget build(BuildContext context) {
    if (paso.hecho) {
      return Container(
        width: 22,
        height: 22,
        decoration: const BoxDecoration(
          color: Mock.verde,
          shape: BoxShape.circle,
        ),
        child: const Icon(Icons.check_rounded, size: 15, color: Colors.white),
      );
    }
    final punto = Container(
      width: 22,
      height: 22,
      decoration: BoxDecoration(
        color: paso.actual ? Mock.azul : Colors.white,
        shape: BoxShape.circle,
        border: Border.all(
          color: paso.actual ? Mock.azul : Mock.borde,
          width: 2,
        ),
      ),
      child: paso.actual
          ? Center(
              child: Container(
                width: 7,
                height: 7,
                decoration: const BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                ),
              ),
            )
          : null,
    );
    if (!paso.actual) return punto;
    return punto
        .animate(onPlay: (c) => c.repeat(reverse: true))
        .scale(
          begin: const Offset(1, 1),
          end: const Offset(1.12, 1.12),
          duration: 800.ms,
        );
  }
}

/// «Califica tu pedido» dentro del seguimiento: estrellas, comentario y enviar.
class _Calificar extends ConsumerStatefulWidget {
  final Pedido pedido;
  const _Calificar({required this.pedido});

  @override
  ConsumerState<_Calificar> createState() => _CalificarState();
}

class _CalificarState extends ConsumerState<_Calificar> {
  int _estrellas = 0;
  bool _enviando = false;
  final _comentario = TextEditingController();

  @override
  void dispose() {
    _comentario.dispose();
    super.dispose();
  }

  Future<void> _enviar() async {
    final p = widget.pedido;
    if (_estrellas == 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Toca las estrellas para calificar')),
      );
      return;
    }
    setState(() => _enviando = true);
    try {
      await ref
          .read(pedidoRepositoryProvider)
          .calificar(
            p.id,
            lavanderiaId: p.lavanderiaId,
            calificacionLavanderia: _estrellas,
            calificacionRepartidor: p.repartidorUid != null ? _estrellas : null,
            comentario: _comentario.text.trim(),
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('¡Gracias por calificar!')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('No se pudo enviar: $e')));
      }
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ya = widget.pedido.calificacionLavanderia;
    final valor = ya ?? _estrellas;
    return TarjetaMock(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            ya == null ? 'Califica tu pedido' : 'Tu calificación',
            style: Mock.fuerte,
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              for (var i = 1; i <= 5; i++)
                GestureDetector(
                  onTap: ya == null
                      ? () => setState(() => _estrellas = i)
                      : null,
                  child: Padding(
                    padding: const EdgeInsets.only(right: 4),
                    child: Icon(
                      i <= valor
                          ? Icons.star_rounded
                          : Icons.star_outline_rounded,
                      size: 34,
                      color: i <= valor ? Mock.naranja : Mock.borde,
                    ),
                  ),
                ),
            ],
          ),
          if (ya == null) ...[
            const SizedBox(height: 8),
            const Text('Comentario (opcional)', style: Mock.etiqueta),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _comentario,
                    decoration: const InputDecoration(
                      hintText: 'Todo impecable, gracias',
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                FilledButton(
                  onPressed: _enviando ? null : _enviar,
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 22,
                      vertical: 14,
                    ),
                  ),
                  child: const Icon(Icons.send_outlined),
                ),
              ],
            ),
          ] else if (widget.pedido.comentarioCalificacion.isNotEmpty)
            Text('«${widget.pedido.comentarioCalificacion}»', style: Mock.sub),
        ],
      ),
    );
  }
}
