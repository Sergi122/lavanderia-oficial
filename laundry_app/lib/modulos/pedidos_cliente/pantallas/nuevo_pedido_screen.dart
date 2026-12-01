import 'package:flutter/material.dart';

import '../../../core/widgets/ui_mock.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';

import '../../../core/routing/rutas.dart';
import '../../../core/sesion/auth_repository.dart';
import '../../../core/contrato/modelos/lavanderia.dart';
import '../../../core/contrato/modelos/pedido.dart';
import '../../../core/contrato/modelos/tipos_prenda.dart';
import '../../../core/widgets/icono_prenda.dart';
import '../../../core/ia/clasificador_prendas.dart';
import '../../../core/routing/rutas_modulos.dart';
import '../../../core/contrato/datos/intencion_pedido_repository.dart';
import '../../../core/contrato/datos/precio_pedido.dart';
import '../../../core/contrato/datos/pedido_repository.dart';

/// Más allá de esta distancia al local no se ofrece recojo a domicilio.
const maxKmRecojo = 30.0;

/// Lo que trae "Realizar pedido": la lavandería y el punto elegido
/// (ubicación actual o casa marcada en el mapa).
class PedidoInicial {
  final Lavanderia lavanderia;
  final LatLng? punto;
  final String? direccion;
  const PedidoInicial({required this.lavanderia, this.punto, this.direccion});
}

class NuevoPedidoScreen extends ConsumerStatefulWidget {
  final Lavanderia lavanderia;
  final LatLng? puntoInicial;
  final String? direccionInicial;
  const NuevoPedidoScreen({
    super.key,
    required this.lavanderia,
    this.puntoInicial,
    this.direccionInicial,
  });

  @override
  ConsumerState<NuevoPedidoScreen> createState() => _NuevoPedidoScreenState();
}

class _NuevoPedidoScreenState extends ConsumerState<NuevoPedidoScreen> {
  late final Map<String, int> _prendas = {for (final tipo in _tipos) tipo: 0};
  final _notasCtrl = TextEditingController();
  final _direccionCtrl = TextEditingController();
  final _cantidadRegularCtrl = TextEditingController();
  TipoEntrega _tipoEntrega = TipoEntrega.clienteLleva;
  ModoCobroRegular _modoRegular = ModoCobroRegular.pieza;
  bool _enviando = false;
  bool _ubicando = false;
  double? _recojoLat;
  double? _recojoLng;
  double? _kmRecojo;
  String? _uid;
  bool _confirmado = false;

  @override
  void initState() {
    super.initState();
    // Sin tipos de ropa regular cargados pero con precio por kilo: va por kilo.
    if (_tiposRegulares.isEmpty && _ofreceKilo) {
      _modoRegular = ModoCobroRegular.kilo;
    }
    final u = ref.read(currentAppUserProvider).valueOrNull;
    final ini = widget.puntoInicial;
    if (ini != null) {
      // Punto elegido en "Realizar pedido": si la lavandería recoge a
      // domicilio, ya queda listo para el repartidor.
      _direccionCtrl.text = widget.direccionInicial ?? '';
      _recojoLat = ini.latitude;
      _recojoLng = ini.longitude;
      if (widget.lavanderia.entregaDomicilio) {
        _tipoEntrega = TipoEntrega.recojoDomicilio;
      }
      _calcularKmDePerfil(ini.latitude, ini.longitude);
    } else if (u != null && u.ubicacionLat != null && u.ubicacionLng != null) {
      // Punto de recojo guardado en el perfil: se usa por defecto.
      _direccionCtrl.text = u.direccion;
      _recojoLat = u.ubicacionLat;
      _recojoLng = u.ubicacionLng;
      _calcularKmDePerfil(u.ubicacionLat!, u.ubicacionLng!);
    }
    if (u != null) {
      _uid = u.uid;
      // Casa en construcción en la ciudad 3D del admin mientras arma el pedido.
      ref
          .read(intencionPedidoRepositoryProvider)
          .empezar(
            clienteUid: u.uid,
            clienteNombre: u.nombre,
            lavanderiaId: widget.lavanderia.id,
            lat: _recojoLat ?? u.ubicacionLat,
            lng: _recojoLng ?? u.ubicacionLng,
          )
          .catchError((_) {});
    }
  }

  /// El costo de envío depende de la distancia real, así que también se
  /// calcula para el punto guardado en el perfil.
  Future<void> _calcularKmDePerfil(double lat, double lng) async {
    final lav = widget.lavanderia;
    if (lav.lat == 0 && lav.lng == 0) return;
    try {
      final tramo = await calcularTramo(
        LatLng(lav.lat, lav.lng),
        LatLng(lat, lng),
      );
      if (!mounted) return;
      setState(() {
        if (tramo.km > maxKmRecojo) {
          // Demasiado lejos: se pide otro punto (botón de ubicación actual).
          _recojoLat = null;
          _recojoLng = null;
          _kmRecojo = null;
        } else {
          _kmRecojo = tramo.km;
        }
      });
    } catch (_) {}
  }

  late final _intenciones = ref.read(intencionPedidoRepositoryProvider);

  /// Solo los tipos de ropa que el admin cargó en «Editar lavandería».
  List<String> get _tipos => widget.lavanderia.precios.keys.toList();

  /// Prendas delicadas: siempre se cobran por pieza.
  List<String> get _tiposEspeciales =>
      _tipos.where((t) => prendasEspeciales.contains(t)).toList();

  /// Ropa regular: se puede cobrar por pieza, por docena o por kilo.
  List<String> get _tiposRegulares =>
      _tipos.where((t) => !prendasEspeciales.contains(t)).toList();

  bool get _ofreceKilo => widget.lavanderia.precioKg != null;
  bool get _hayModoAlternativo => _ofreceKilo && _tiposRegulares.isNotEmpty;

  double _precioDe(String tipo) =>
      widget.lavanderia.precios[tipo] ?? precioPorDefecto;

  @override
  void dispose() {
    // Salió sin enviar: la construcción se cancela.
    if (!_confirmado && _uid != null) {
      _intenciones.cancelar(_uid!).catchError((_) {});
    }
    _notasCtrl.dispose();
    _direccionCtrl.dispose();
    _cantidadRegularCtrl.dispose();
    super.dispose();
  }

  int get _totalPrendasEspeciales =>
      _tiposEspeciales.fold(0, (a, t) => a + (_prendas[t] ?? 0));

  int get _totalPrendasRegularesPorPieza =>
      _modoRegular == ModoCobroRegular.pieza
      ? _tiposRegulares.fold(0, (a, t) => a + (_prendas[t] ?? 0))
      : 0;

  double get _cantidadRegularIngresada =>
      double.tryParse(_cantidadRegularCtrl.text.trim()) ?? 0;

  /// Descuento por volumen (mezclando tipos): sube por cada docena completa
  /// de ropa regular en el pedido, hasta el tope que puso el admin.
  double get _descuentoPorcentajeAplicado =>
      widget.lavanderia.descuentoParaPiezas(_totalPrendasRegularesPorPieza);

  double get _costoPrendas => costoPrendasPara(
    widget.lavanderia,
    _prendas,
    _modoRegular,
    _cantidadRegularIngresada,
  );

  double get _costoEnvio {
    if (_tipoEntrega != TipoEntrega.recojoDomicilio) return 0;
    final km = _kmRecojo;
    return km == null
        ? widget.lavanderia.costoEnvio
        : widget.lavanderia.costoEnvioPara(km);
  }

  double get _costoTotal => _costoPrendas + _costoEnvio;

  bool get _hayAlgoQueLavar {
    if (_modoRegular != ModoCobroRegular.pieza && _cantidadRegularIngresada > 0)
      return true;
    return _totalPrendasEspeciales + _totalPrendasRegularesPorPieza > 0;
  }

  Future<void> _usarMiUbicacion() async {
    setState(() => _ubicando = true);
    String? error;
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        error = 'Activa la ubicación (GPS) de tu celular';
      } else {
        var permiso = await Geolocator.checkPermission();
        if (permiso == LocationPermission.denied) {
          permiso = await Geolocator.requestPermission();
        }
        if (permiso == LocationPermission.denied ||
            permiso == LocationPermission.deniedForever) {
          error = 'Necesitamos permiso de ubicación para el recojo';
        } else {
          final pos = await Geolocator.getCurrentPosition(
            locationSettings: const LocationSettings(
              accuracy: LocationAccuracy.high,
            ),
          );
          _recojoLat = pos.latitude;
          _recojoLng = pos.longitude;
          if (_uid != null) {
            _intenciones
                .moverPunto(_uid!, pos.latitude, pos.longitude)
                .catchError((_) {});
          }
          final lav = widget.lavanderia;
          // una lavandería sin coordenadas (0,0) daría un costo absurdo
          if (lav.lat != 0 || lav.lng != 0) {
            final tramo = await calcularTramo(
              LatLng(lav.lat, lav.lng),
              LatLng(pos.latitude, pos.longitude),
            );
            _kmRecojo = tramo.km;
            if (tramo.km > maxKmRecojo) {
              error =
                  'Estás a ${tramo.km.toStringAsFixed(0)} km de esta lavandería: '
                  'es demasiado lejos para el recojo (máx. ${maxKmRecojo.toStringAsFixed(0)} km)';
              _recojoLat = null;
              _recojoLng = null;
              _kmRecojo = null;
            }
          }
        }
      }
    } catch (_) {
      error = 'No pudimos obtener tu ubicación';
    }
    if (!mounted) return;
    setState(() => _ubicando = false);
    if (error != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error)));
    }
  }

  Future<void> _confirmar() async {
    if (!_hayAlgoQueLavar) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Agrega al menos una prenda')),
      );
      return;
    }
    if (_tipoEntrega == TipoEntrega.recojoDomicilio &&
        _direccionCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Ingresa la dirección donde recogemos tu ropa'),
        ),
      );
      return;
    }

    if (_tipoEntrega == TipoEntrega.recojoDomicilio && _recojoLat == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Marca tu ubicación con el botón para que el repartidor llegue',
          ),
        ),
      );
      return;
    }

    setState(() => _enviando = true);
    try {
      final prendasAEnviar = <String, int>{
        for (final t in _tiposEspeciales) t: _prendas[t] ?? 0,
        if (_modoRegular == ModoCobroRegular.pieza)
          for (final t in _tiposRegulares) t: _prendas[t] ?? 0,
      }..removeWhere((_, v) => v == 0);

      final pedidoId = await ref
          .read(pedidoRepositoryProvider)
          .crearPedido(
            clienteNombre:
                ref.read(currentAppUserProvider).valueOrNull?.nombre ?? '',
            lavanderiaId: widget.lavanderia.id,
            lavanderiaNombre: widget.lavanderia.nombre,
            prendas: prendasAEnviar,
            notas: _notasCtrl.text.trim(),
            tipoEntrega: _tipoEntrega,
            direccionRecojo: _tipoEntrega == TipoEntrega.recojoDomicilio
                ? _direccionCtrl.text.trim()
                : '',
            recojoLat: _tipoEntrega == TipoEntrega.recojoDomicilio
                ? _recojoLat
                : null,
            recojoLng: _tipoEntrega == TipoEntrega.recojoDomicilio
                ? _recojoLng
                : null,
            costoPrendas: _costoPrendas,
            costoEnvio: _costoEnvio,
            modoRopaRegular: _modoRegular,
            cantidadRopaRegular: _modoRegular == ModoCobroRegular.pieza
                ? 0
                : _cantidadRegularIngresada,
          );
      _confirmado = true;
      if (_uid != null) {
        _intenciones.confirmar(_uid!, pedidoId).catchError((_) {});
      }
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('¡Pedido enviado!')));
        context.go('/cliente');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Error al enviar: $e')));
      }
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  /// Fila «ícono · prenda · Bs 35 · − n +» como en el mockup.
  Widget _filaContador(String tipo) {
    final cantidad = _prendas[tipo] ?? 0;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          IconoPrenda(
            tipo,
            tamano: 30,
            elegidos: widget.lavanderia.iconosServicios,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              tipo,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 15, color: Mock.tinta),
            ),
          ),
          Text(
            'Bs ${_precioDe(tipo).toStringAsFixed(0)}',
            style: const TextStyle(color: Mock.gris, fontSize: 13),
          ),
          const SizedBox(width: 8),
          ContadorMock(
            valor: '$cantidad',
            onMenos: cantidad > 0
                ? () => setState(() => _prendas[tipo] = cantidad - 1)
                : null,
            onMas: () => setState(() => _prendas[tipo] = cantidad + 1),
          ),
        ],
      ),
    );
  }

  void _cambiarKg(double delta) {
    final nuevo = (_cantidadRegularIngresada + delta).clamp(0, 99).toDouble();
    setState(() {
      _cantidadRegularCtrl.text = nuevo == nuevo.roundToDouble()
          ? nuevo.toStringAsFixed(0)
          : nuevo.toStringAsFixed(1);
    });
  }

  Widget _opcionEntrega(
    TipoEntrega tipo,
    IconData icono,
    String texto, {
    bool habilitada = true,
  }) {
    final elegida = _tipoEntrega == tipo;
    return Expanded(
      child: Opacity(
        opacity: habilitada ? 1 : 0.45,
        child: TarjetaMock(
          resaltada: elegida,
          color: elegida ? Mock.azulSuave : Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          onTap: habilitada ? () => setState(() => _tipoEntrega = tipo) : null,
          child: Row(
            children: [
              Icon(icono, color: elegida ? Mock.azul : Mock.gris, size: 22),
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
              Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: elegida ? Mock.azul : Mock.borde,
                    width: elegida ? 6 : 1.5,
                  ),
                  color: Colors.white,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// La IA cuenta las prendas a partir de fotos; el cliente puede corregir
  /// el conteo después con los contadores de siempre.
  Future<void> _identificarConFoto() async {
    final r = await abrirRegistrarPrendas<Map<String, int>>(
      context,
      lavanderia: widget.lavanderia,
    );
    if (r == null || !mounted) return;
    final fuera = <String>[];
    setState(() {
      for (final e in r.entries) {
        if (_prendas.containsKey(e.key)) {
          _prendas[e.key] = e.value;
        } else {
          fuera.add(e.key);
        }
      }
    });
    if (fuera.isNotEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Esta lavandería no recibe: ${fuera.join(', ')}'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final lav = widget.lavanderia;
    return Scaffold(
      appBar: const BarraMock(titulo: 'Realizar pedido'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        children: [
          TarjetaMock(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                const IconoCaja(
                  Icons.storefront_outlined,
                  color: Mock.verde,
                  tam: 46,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        lav.nombre,
                        style: Mock.fuerte.copyWith(fontSize: 16),
                      ),
                      Text(
                        [
                          if (lav.direccion.isNotEmpty) lav.direccion,
                          if (_kmRecojo != null)
                            '${_kmRecojo!.toStringAsFixed(1)} km',
                        ].join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Mock.sub,
                      ),
                    ],
                  ),
                ),
                if (Navigator.canPop(context))
                  TextButton(
                    onPressed: () => Navigator.maybePop(context),
                    child: const Text(
                      'Cambiar',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
              ],
            ),
          ),
          if (_tipos.isEmpty && !_ofreceKilo) ...[
            const SizedBox(height: 12),
            const TarjetaMock(
              child: Text(
                'Esta lavandería todavía no cargó sus tipos de ropa ni sus precios.',
                style: Mock.sub,
              ),
            ),
          ],
          if (_tiposRegulares.isNotEmpty || _ofreceKilo) ...[
            const SizedBox(height: 12),
            TarjetaMock(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Ropa regular', style: Mock.fuerte),
                            Text(
                              _modoRegular == ModoCobroRegular.kilo
                                  ? 'Bs ${lav.precioKg!.toStringAsFixed(0)} por kilo · aprox.'
                                  : 'Por pieza · descuento por docena',
                              style: Mock.sub,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (_hayModoAlternativo) ...[
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        ChipMock(
                          texto: 'Por kilo',
                          elegido: _modoRegular == ModoCobroRegular.kilo,
                          onTap: () => setState(
                            () => _modoRegular = ModoCobroRegular.kilo,
                          ),
                        ),
                        const SizedBox(width: 8),
                        ChipMock(
                          texto: 'Por pieza',
                          elegido: _modoRegular == ModoCobroRegular.pieza,
                          onTap: () => setState(
                            () => _modoRegular = ModoCobroRegular.pieza,
                          ),
                        ),
                      ],
                    ),
                  ],
                  if (_modoRegular == ModoCobroRegular.kilo) ...[
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        IconoCaja(
                          Icons.scale_outlined,
                          color: Mock.azul,
                          tam: 40,
                        ),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '¿Cuántos kilos?',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: Mock.tinta,
                                ),
                              ),
                              Text(
                                'Toda tu ropa regular junta',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: Mock.gris,
                                ),
                              ),
                            ],
                          ),
                        ),
                        ContadorMock(
                          valor:
                              '${_cantidadRegularCtrl.text.isEmpty ? '0' : _cantidadRegularCtrl.text} kg',
                          onMenos: _cantidadRegularIngresada > 0
                              ? () => _cambiarKg(-0.5)
                              : null,
                          onMas: () => _cambiarKg(0.5),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      _cantidadRegularIngresada > 0
                          ? 'Aprox. Bs ${(_cantidadRegularIngresada * lav.precioKg!).toStringAsFixed(2)}. '
                                'La lavandería pesa tu ropa al recibirla y ajusta el total al peso real.'
                          : 'La lavandería pesa tu ropa al recibirla y ajusta el total al peso real.',
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: Mock.gris,
                        height: 1.35,
                      ),
                    ),
                  ],
                  if (_modoRegular == ModoCobroRegular.pieza) ...[
                    const SizedBox(height: 6),
                    for (final tipo in _tiposRegulares) _filaContador(tipo),
                    if (_descuentoPorcentajeAplicado > 0)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          '$_totalPrendasRegularesPorPieza piezas = descuento por volumen de '
                          '${_descuentoPorcentajeAplicado.toStringAsFixed(0)} %',
                          style: TextStyle(
                            color: Mock.azul,
                            fontWeight: FontWeight.w600,
                            fontSize: 12,
                          ),
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ],
          if (_tiposEspeciales.isNotEmpty) ...[
            const SizedBox(height: 12),
            TarjetaMock(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Prendas delicadas (por pieza)',
                    style: Mock.fuerte,
                  ),
                  const SizedBox(height: 6),
                  for (final tipo in _tiposEspeciales) _filaContador(tipo),
                ],
              ),
            ),
          ],
          if (clasificadorDisponible) ...[
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: _identificarConFoto,
              icon: const Icon(Icons.auto_awesome_outlined),
              label: const Text('Contar mis prendas con fotos (IA)'),
              style: FilledButton.styleFrom(
                backgroundColor: Mock.azulSuave,
                foregroundColor: Mock.azul,
                padding: const EdgeInsets.symmetric(vertical: 16),
              ),
            ),
          ],
          const SizedBox(height: 18),
          const Text('¿Cómo prefieres tu entrega?', style: Mock.seccion),
          const SizedBox(height: 10),
          Row(
            children: [
              _opcionEntrega(
                TipoEntrega.clienteLleva,
                Icons.storefront_outlined,
                'Yo llevo mis prendas',
              ),
              const SizedBox(width: 10),
              _opcionEntrega(
                TipoEntrega.recojoDomicilio,
                Icons.local_shipping_outlined,
                'Recojo a domicilio',
                habilitada: lav.entregaDomicilio,
              ),
            ],
          ),
          if (!lav.entregaDomicilio)
            const Padding(
              padding: EdgeInsets.only(top: 6),
              child: Text(
                'Esta lavandería aún no ofrece recojo a domicilio.',
                style: Mock.sub,
              ),
            ),
          if (_tipoEntrega == TipoEntrega.recojoDomicilio) ...[
            const SizedBox(height: 14),
            CampoMock(
              etiqueta: 'Dirección de recojo',
              child: TextField(
                controller: _direccionCtrl,
                decoration: InputDecoration(
                  hintText: 'Calle, número y zona',
                  prefixIcon: const Icon(Icons.location_on_outlined),
                  suffixIcon: IconButton(
                    tooltip: 'Usar mi ubicación actual',
                    onPressed: _ubicando ? null : _usarMiUbicacion,
                    icon: _ubicando
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Icon(
                            _recojoLat == null
                                ? Icons.near_me_outlined
                                : Icons.check_circle,
                            color: _recojoLat == null ? Mock.gris : Mock.exito,
                          ),
                  ),
                ),
              ),
            ),
            if (_kmRecojo != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  'A ${_kmRecojo!.toStringAsFixed(1)} km de la lavandería · '
                  'envío Bs ${_costoEnvio.toStringAsFixed(0)}',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: Mock.azul,
                    fontSize: 12.5,
                  ),
                ),
              )
            else if (_recojoLat == null)
              const Padding(
                padding: EdgeInsets.only(top: 6),
                child: Text(
                  'Toca la flecha para marcar tu ubicación y que el repartidor llegue.',
                  style: Mock.sub,
                ),
              ),
          ],
          const SizedBox(height: 14),
          CampoMock(
            etiqueta: 'Notas para la lavandería (opcional)',
            child: TextField(
              controller: _notasCtrl,
              maxLines: 2,
              decoration: const InputDecoration(
                hintText: 'Ej.: la camisa blanca tiene una mancha',
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: Mock.borde)),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
            child: Row(
              children: [
                Expanded(
                  flex: 4,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _costoEnvio > 0
                            ? 'Total estimado · envío Bs ${_costoEnvio.toStringAsFixed(0)}'
                            : 'Total estimado',
                        style: Mock.sub,
                      ),
                      Text(
                        'Bs ${_costoTotal.toStringAsFixed(2)}',
                        style: const TextStyle(
                          fontSize: 21,
                          fontWeight: FontWeight.w800,
                          color: Mock.tinta,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 5,
                  child: FilledButton(
                    onPressed: _enviando ? null : _confirmar,
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 16,
                      ),
                      textStyle: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                      ),
                    ),
                    child: _enviando
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Text('Confirmar pedido'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
