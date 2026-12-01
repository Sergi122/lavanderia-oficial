import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/sesion/auth_repository.dart';
import '../../../core/contrato/datos/lavanderia_repository.dart';
import '../../../core/contrato/datos/precio_pedido.dart';
import '../../../core/ia/clasificador_prendas.dart';
import '../../../core/contrato/modelos/lavanderia.dart';
import '../../../core/contrato/modelos/pedido.dart';
import '../../../core/widgets/icono_prenda.dart';
import '../../../core/widgets/ui_mock.dart';

/// Una foto ya clasificada por la IA.
class _Foto {
  final Uint8List bytes;
  final List<PrediccionPrenda> predicciones;
  String? servicioElegido;
  _Foto(this.bytes, this.predicciones);
}

/// El recepcionista fotografía cada prenda; la IA (MobileNetV2 + TFLite)
/// propone el tipo y él confirma o corrige. Al terminar se guardan las
/// prendas contadas y el precio con la lista de la lavandería: el monto del
/// cliente se reemplaza por este.
///
/// Sin [pedido] es el modo cliente: identifica sus prendas con fotos al armar
/// el pedido y devuelve el conteo (Map<String, int>) con Navigator.pop.
class RegistrarPrendasScreen extends ConsumerStatefulWidget {
  final Pedido? pedido;
  final Lavanderia? lavanderia;

  /// Solo para pruebas automáticas: entrega la foto sin abrir la cámara.
  final Future<Uint8List?> Function(ImageSource fuente)? selectorFoto;

  /// Solo para pruebas automáticas: reemplaza al modelo (en la VM de pruebas
  /// no hay runtime de TensorFlow Lite).
  final Future<List<PrediccionPrenda>> Function(Uint8List imagen)?
  clasificador;
  const RegistrarPrendasScreen({
    super.key,
    this.pedido,
    this.lavanderia,
    this.selectorFoto,
    this.clasificador,
  });

  @override
  ConsumerState<RegistrarPrendasScreen> createState() =>
      _RegistrarPrendasScreenState();
}

class _RegistrarPrendasScreenState
    extends ConsumerState<RegistrarPrendasScreen> {
  final _conteo = <String, int>{};
  final _fotos = <_Foto>[];
  bool _analizando = false;
  bool _guardando = false;
  String? _error;
  late final _kgCtrl = TextEditingController(
    text: widget.pedido?.modoRopaRegular == ModoCobroRegular.kilo
        ? widget.pedido!.cantidadRopaRegular.toStringAsFixed(1)
        : '',
  );

  Pedido? get p => widget.pedido;
  bool get _porKilo => p?.modoRopaRegular == ModoCobroRegular.kilo;

  @override
  void dispose() {
    _kgCtrl.dispose();
    super.dispose();
  }

  int get _totalContado => _conteo.values.fold(0, (a, b) => a + b);

  void _sumar(String servicio, int n) => setState(() {
    final v = (_conteo[servicio] ?? 0) + n;
    if (v <= 0) {
      _conteo.remove(servicio);
    } else {
      _conteo[servicio] = v;
    }
  });

  Future<void> _fotografiar(Lavanderia? lav, ImageSource fuente) async {
    final Uint8List? bytes;
    if (widget.selectorFoto != null) {
      bytes = await widget.selectorFoto!(fuente);
    } else {
      final archivo = await ImagePicker().pickImage(
        source: fuente,
        maxWidth: 900,
        imageQuality: 85,
      );
      bytes = await archivo?.readAsBytes();
    }
    if (bytes == null) return;
    setState(() {
      _analizando = true;
      _error = null;
    });
    try {
      final pred = await (widget.clasificador ?? clasificarPrenda)(bytes);
      final foto = _Foto(bytes, pred);
      // Si la IA está segura, se cuenta sola; si no, espera que el
      // recepcionista elija entre las opciones.
      if (pred.isNotEmpty && pred.first.confianza >= confianzaMinima) {
        foto.servicioElegido = servicioParaClase(lav, pred.first.clase);
        _sumar(foto.servicioElegido!, 1);
      }
      setState(() => _fotos.insert(0, foto));
    } catch (e) {
      setState(() => _error = 'No se pudo analizar la foto: $e');
    } finally {
      if (mounted) setState(() => _analizando = false);
    }
  }

  void _elegir(_Foto f, String servicio) {
    if (f.servicioElegido != null) _sumar(f.servicioElegido!, -1);
    f.servicioElegido = servicio;
    _sumar(servicio, 1);
  }

  Future<String?> _elegirOtro(Lavanderia? lav) {
    final opciones = <String>{
      ...?lav?.precios.keys,
      ...nombrePorClase.values,
    }.toList();
    return showModalBottomSheet<String>(
      context: context,
      builder: (c) => SafeArea(
        child: GridView.count(
          crossAxisCount: 3,
          shrinkWrap: true,
          padding: const EdgeInsets.all(14),
          childAspectRatio: 1.05,
          children: [
            for (final o in opciones)
              InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => Navigator.pop(c, o),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconoPrenda(
                      o,
                      tamano: 46,
                      elegidos: lav?.iconosServicios ?? const {},
                    ),
                    const SizedBox(height: 4),
                    Text(
                      o,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      style: const TextStyle(fontSize: 11),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  double _costo(Lavanderia? lav) {
    if (lav == null) return p?.costoPrendas ?? 0;
    final kg = double.tryParse(_kgCtrl.text.replaceAll(',', '.')) ?? 0;
    return costoPrendasPara(
      lav,
      _conteo,
      p?.modoRopaRegular ?? ModoCobroRegular.pieza,
      kg,
    );
  }

  bool _cobrado = false;

  Future<void> _confirmar(Lavanderia? lav) async {
    if (lav == null) return;
    final p = this.p;
    if (p == null) {
      Navigator.pop(context, Map<String, int>.of(_conteo));
      return;
    }
    setState(() => _guardando = true);
    try {
      final uid = ref.read(firebaseAuthProvider).currentUser?.uid;
      final kg = double.tryParse(_kgCtrl.text.replaceAll(',', '.'));
      await ref.read(firestoreProvider).collection('pedidos').doc(p.id).update({
        'prendas': _conteo,
        'costoPrendas': _costo(lav),
        'precioConfirmado': true,
        if (_cobrado) 'cobradoEfectivo': true,
        'prendasPorIA': _fotos.where((f) => f.servicioElegido != null).length,
        if (_porKilo && kg != null) 'cantidadRopaRegular': kg,
        if (p.ropaRecibidaEn == null)
          'ropaRecibidaEn': FieldValue.serverTimestamp(),
        if (p.ropaRecibidaEn == null) 'ropaRecibidaPor': uid,
      });
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      setState(() => _error = 'No se pudo guardar: $e');
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  double get _kg => double.tryParse(_kgCtrl.text.replaceAll(',', '.')) ?? 0;

  void _cambiarKg(double d) => setState(() {
    final v = (_kg + d).clamp(0, 99).toDouble();
    _kgCtrl.text = v.toStringAsFixed(1);
  });

  Future<void> _aMano(Lavanderia? lav) async {
    final s = await _elegirOtro(lav);
    if (s != null) _sumar(s, 1);
  }

  Widget _botonesFoto(Lavanderia? lav, {bool aMano = true}) {
    ButtonStyle estilo() => OutlinedButton.styleFrom(
      side: BorderSide(color: Mock.azul),
      padding: const EdgeInsets.symmetric(vertical: 13),
    );
    return Row(
      children: [
        if (clasificadorDisponible) ...[
          Expanded(
            child: OutlinedButton.icon(
              style: estilo(),
              onPressed: _analizando
                  ? null
                  : () => _fotografiar(lav, ImageSource.camera),
              icon: const Icon(Icons.photo_camera_outlined),
              label: const Text('Foto'),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: OutlinedButton.icon(
              style: estilo(),
              onPressed: _analizando
                  ? null
                  : () => _fotografiar(lav, ImageSource.gallery),
              icon: const Icon(Icons.photo_library_outlined),
              label: const Text('Galería'),
            ),
          ),
        ],
        if (aMano) ...[
          if (clasificadorDisponible) const SizedBox(width: 8),
          Expanded(
            child: OutlinedButton.icon(
              style: estilo(),
              onPressed: () => _aMano(lav),
              icon: const Icon(Icons.add_rounded),
              label: const Text('A mano'),
            ),
          ),
        ],
      ],
    );
  }

  Widget _estadoIA() => Column(
    children: [
      if (_analizando)
        const Padding(
          padding: EdgeInsets.only(top: 10),
          child: LinearProgressIndicator(),
        ),
      if (_error != null)
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Text(_error!, style: const TextStyle(color: Mock.rojo)),
        ),
      if (!clasificadorDisponible)
        const Padding(
          padding: EdgeInsets.only(top: 8),
          child: Text(
            'La IA no está disponible en este dispositivo: cuenta las prendas a mano.',
            style: Mock.sub,
          ),
        ),
    ],
  );

  /// Modo cliente (WF-05): foto grande, sugerencia de la IA y el conteo.
  Widget _modoCliente(Lavanderia? lav, Map<String, String> elegidos) {
    final ultima = _fotos.isEmpty ? null : _fotos.first;
    final top = ultima?.predicciones.take(3).toList() ?? const [];
    final sugerida = top.isEmpty
        ? null
        : servicioParaClase(lav, top.first.clase);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
      children: [
        Container(
          height: 210,
          decoration: BoxDecoration(
            color: const Color(0xFF0B1B30),
            borderRadius: BorderRadius.circular(22),
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (ultima != null)
                Image.memory(ultima.bytes, fit: BoxFit.cover)
              else
                Center(
                  child: Container(
                    width: 150,
                    height: 150,
                    decoration: const BoxDecoration(
                      color: Color(0xFF2B3C52),
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: const IconoPrenda('Camisas / blusas', tamano: 96),
                  ),
                ),
              Positioned(
                left: 12,
                top: 12,
                child: PildoraEstado(
                  'IA en tu teléfono',
                  icono: Icons.auto_awesome,
                  fondo: Colors.white,
                ),
              ),
            ],
          ),
        ),
        _estadoIA(),
        if (ultima != null && sugerida != null) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
            decoration: BoxDecoration(
              color: Mock.azulSuave,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        ultima.servicioElegido == null
                            ? 'Parece: ${nombrePorClase[top.first.clase] ?? sugerida}'
                            : 'Contada: ${ultima.servicioElegido}',
                        style: Mock.fuerte.copyWith(fontSize: 16),
                      ),
                      Text(
                        'Confianza ${(top.first.confianza * 100).round()} %',
                        style: TextStyle(
                          color: Mock.azul,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                if (ultima.servicioElegido == null)
                  FilledButton.icon(
                    onPressed: () => _elegir(ultima, sugerida),
                    icon: const Icon(Icons.check_rounded),
                    label: const Text('Confirmar'),
                  ),
              ],
            ),
          ),
          if (top.length > 1) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                const Text('¿No es?', style: Mock.sub),
                const SizedBox(width: 8),
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final pr in top.skip(1))
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChipMock(
                              texto:
                                  '${nombrePorClase[pr.clase] ?? pr.clase} ${(pr.confianza * 100).round()} %',
                              onTap: () => _elegir(
                                ultima,
                                servicioParaClase(lav, pr.clase),
                              ),
                            ),
                          ),
                        ChipMock(
                          texto: 'Otra',
                          onTap: () async {
                            final s = await _elegirOtro(lav);
                            if (s != null) _elegir(ultima, s);
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
        const SizedBox(height: 14),
        _botonesFoto(lav),
        const SizedBox(height: 14),
        TarjetaMock(
          child: Column(
            children: [
              Row(
                children: [
                  const Expanded(child: Text('Tu conteo', style: Mock.fuerte)),
                  Text(
                    '$_totalContado prendas',
                    style: TextStyle(
                      color: Mock.azul,
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
              if (_conteo.isEmpty)
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: Text(
                    'Saca una foto de cada prenda, extendida y con buena luz.',
                    style: Mock.sub,
                  ),
                ),
              for (final e in _conteo.entries)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Row(
                    children: [
                      IconoPrenda(e.key, tamano: 34, elegidos: elegidos),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          e.key,
                          style: const TextStyle(
                            fontSize: 15,
                            color: Mock.tinta,
                          ),
                        ),
                      ),
                      ContadorMock(
                        valor: '${e.value}',
                        onMenos: () => _sumar(e.key, -1),
                        onMas: () => _sumar(e.key, 1),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  /// Modo recepción (WF-08): declarado vs. real, peso, total y confirmar.
  Widget _modoRecepcion(
    Pedido p,
    Lavanderia? lav,
    Map<String, String> elegidos,
  ) {
    final declarado = {
      for (final e in p.prendas.entries)
        if (e.value > 0) e.key: e.value,
    };
    final filas = {...declarado.keys, ..._conteo.keys}.toList();
    final faltan = [
      for (final k in declarado.keys)
        if ((_conteo[k] ?? 0) < declarado[k]!)
          '${declarado[k]! - (_conteo[k] ?? 0)} ${k.toLowerCase()}',
    ];
    final llego = p.ropaRecibidaEn != null || p.ropaLlegoALavanderia;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
      children: [
        TarjetaMock(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Iniciales(p.clienteNombre, tam: 44),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      p.clienteNombre,
                      style: Mock.fuerte.copyWith(fontSize: 16),
                    ),
                    Text(
                      p.tipoEntrega == TipoEntrega.recojoDomicilio
                          ? 'Recojo a domicilio${p.direccionRecojo.isEmpty ? '' : ' · ${p.direccionRecojo}'}'
                          : 'Lo trae el cliente',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Mock.sub,
                    ),
                  ],
                ),
              ),
              PildoraEstado(
                llego ? 'Llegó' : 'Por recibir',
                color: llego ? Mock.azul : Mock.naranja,
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        TarjetaMock(
          child: Column(
            children: [
              const Row(
                children: [
                  Expanded(child: Text('PRENDA', style: _cabecera)),
                  SizedBox(
                    width: 60,
                    child: Text(
                      'DECLARÓ',
                      textAlign: TextAlign.center,
                      style: _cabecera,
                    ),
                  ),
                  SizedBox(
                    width: 104,
                    child: Text(
                      'REAL',
                      textAlign: TextAlign.center,
                      style: _cabecera,
                    ),
                  ),
                ],
              ),
              if (filas.isEmpty)
                const Padding(
                  padding: EdgeInsets.only(top: 10),
                  child: Text(
                    'Sin prendas todavía: cuenta con IA o a mano.',
                    style: Mock.sub,
                  ),
                ),
              for (final k in filas)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Row(
                    children: [
                      IconoPrenda(k, tamano: 30, elegidos: elegidos),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          k,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14.5,
                            color: Mock.tinta,
                          ),
                        ),
                      ),
                      SizedBox(
                        width: 60,
                        child: Text(
                          '${declarado[k] ?? 0}',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Mock.gris,
                            fontSize: 15,
                          ),
                        ),
                      ),
                      SizedBox(
                        width: 104,
                        child: _CeldaReal(
                          valor: _conteo[k] ?? 0,
                          esperado: declarado[k] ?? 0,
                          onMenos: () => _sumar(k, -1),
                          onMas: () => _sumar(k, 1),
                        ),
                      ),
                    ],
                  ),
                ),
              if (faltan.isNotEmpty && _conteo.isNotEmpty) ...[
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Mock.naranjaSuave,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.warning_amber_rounded,
                        color: Mock.naranja,
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Falta ${faltan.join(', ')}: avisaremos al cliente',
                          style: const TextStyle(
                            color: Color(0xFFB7791F),
                            fontWeight: FontWeight.w600,
                            fontSize: 12.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () => setState(() {
                  _conteo
                    ..clear()
                    ..addAll(declarado);
                }),
                style: OutlinedButton.styleFrom(
                  side: BorderSide(color: Mock.azul),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                child: const Text('Usar declarado'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton.icon(
                onPressed: !clasificadorDisponible || _analizando
                    ? null
                    : () => _fotografiar(lav, ImageSource.camera),
                icon: const Icon(Icons.auto_awesome_outlined),
                label: const Text('Contar con IA'),
                style: FilledButton.styleFrom(
                  backgroundColor: Mock.azulSuave,
                  foregroundColor: Mock.azul,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
            ),
          ],
        ),
        _estadoIA(),
        for (final f in _fotos)
          _FotoClasificada(
            foto: f,
            lav: lav,
            onElegir: (s) => _elegir(f, s),
            onOtra: () async {
              final s = await _elegirOtro(lav);
              if (s != null) _elegir(f, s);
            },
          ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => _aMano(lav),
            icon: const Icon(Icons.add_rounded),
            label: const Text('Agregar prenda a mano'),
          ),
        ),
        if (_porKilo) ...[
          const SizedBox(height: 4),
          TarjetaMock(
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Peso real (ropa regular)',
                        style: Mock.fuerte,
                      ),
                      Text(
                        'Declarado: ${p.cantidadRopaRegular.toStringAsFixed(1)} kg',
                        style: Mock.sub,
                      ),
                    ],
                  ),
                ),
                ContadorMock(
                  valor: '${_kg.toStringAsFixed(1)} kg',
                  onMenos: _kg > 0 ? () => _cambiarKg(-0.1) : null,
                  onMas: () => _cambiarKg(0.1),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  static const _cabecera = TextStyle(
    color: Mock.gris,
    fontSize: 11,
    fontWeight: FontWeight.w700,
    letterSpacing: 0.4,
  );

  @override
  Widget build(BuildContext context) {
    final p = this.p;
    final lav =
        widget.lavanderia ??
        (p == null
            ? null
            : ref.watch(lavanderiaPorIdProvider(p.lavanderiaId)).valueOrNull);
    final elegidos = lav?.iconosServicios ?? const <String, String>{};
    final costo = _costo(lav);
    final puedeConfirmar =
        !_guardando && lav != null && (_totalContado > 0 || _porKilo);

    return Scaffold(
      appBar: BarraMock(
        titulo: p == null
            ? 'Identificar mis prendas'
            : 'Recepción · ${codigoDePedido(p.id)}',
      ),
      body: p == null
          ? _modoCliente(lav, elegidos)
          : _modoRecepcion(p, lav, elegidos),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (p != null) ...[
                Container(
                  padding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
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
                            Text(
                              'Total a cobrar · el cliente calculó Bs ${p.costoPrendas.toStringAsFixed(0)}',
                              style: const TextStyle(
                                color: Mock.verde,
                                fontSize: 12,
                              ),
                            ),
                            Text(
                              'Bs ${(costo + p.costoEnvio).toStringAsFixed(2)}',
                              style: const TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w800,
                                color: Mock.tinta,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (p.tipoEntrega == TipoEntrega.clienteLleva) ...[
                        Switch(
                          value: _cobrado,
                          activeTrackColor: Mock.verde,
                          onChanged: (v) => setState(() => _cobrado = v),
                        ),
                        const Text(
                          'Cobrado',
                          style: TextStyle(color: Mock.tinta),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 10),
              ] else ...[
                Text(
                  'Estimado con la lista de la lavandería: Bs ${costo.toStringAsFixed(0)}',
                  textAlign: TextAlign.center,
                  style: Mock.sub,
                ),
                const SizedBox(height: 6),
              ],
              FilledButton.icon(
                onPressed: puedeConfirmar ? () => _confirmar(lav) : null,
                icon: Icon(
                  p == null ? Icons.done_all_rounded : Icons.check_rounded,
                ),
                label: Text(
                  _guardando
                      ? 'Guardando…'
                      : (p == null
                            ? 'Usar este conteo'
                            : 'Confirmar recepción'),
                ),
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Casilla «REAL»: verde si coincide con lo declarado, roja si falta.
class _CeldaReal extends StatelessWidget {
  final int valor;
  final int esperado;
  final VoidCallback onMenos;
  final VoidCallback onMas;
  const _CeldaReal({
    required this.valor,
    required this.esperado,
    required this.onMenos,
    required this.onMas,
  });

  @override
  Widget build(BuildContext context) {
    final ok = valor >= esperado && valor > 0;
    final color = ok ? Mock.exito : (valor < esperado ? Mock.rojo : Mock.gris);
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _mini(Icons.remove_rounded, valor > 0 ? onMenos : null),
        Container(
          width: 40,
          height: 30,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.13),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            '$valor',
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w800,
              fontSize: 15,
            ),
          ),
        ),
        _mini(Icons.add_rounded, onMas),
      ],
    );
  }

  Widget _mini(IconData i, VoidCallback? f) => InkWell(
    customBorder: const CircleBorder(),
    onTap: f,
    child: Padding(
      padding: const EdgeInsets.all(4),
      child: Icon(i, size: 18, color: f == null ? Mock.borde : Mock.gris),
    ),
  );
}

class _FotoClasificada extends StatelessWidget {
  final _Foto foto;
  final Lavanderia? lav;
  final void Function(String servicio) onElegir;
  final VoidCallback onOtra;
  const _FotoClasificada({
    required this.foto,
    required this.lav,
    required this.onElegir,
    required this.onOtra,
  });

  @override
  Widget build(BuildContext context) {
    final top = foto.predicciones.take(3).toList();
    final segura = top.isNotEmpty && top.first.confianza >= confianzaMinima;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.memory(
              foto.bytes,
              width: 76,
              height: 76,
              fit: BoxFit.cover,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  foto.servicioElegido ??
                      (segura ? '' : 'No estoy segura, ¿qué prenda es?'),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final pr in top)
                      ChoiceChip(
                        avatar: IconoPrenda(pr.clase, tamano: 20),
                        label: Text(
                          '${nombrePorClase[pr.clase] ?? pr.clase} ${(pr.confianza * 100).round()}%',
                          style: const TextStyle(fontSize: 12),
                        ),
                        selected:
                            foto.servicioElegido ==
                            servicioParaClase(lav, pr.clase),
                        onSelected: (_) =>
                            onElegir(servicioParaClase(lav, pr.clase)),
                      ),
                    ActionChip(
                      label: const Text('Otra', style: TextStyle(fontSize: 12)),
                      onPressed: onOtra,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
