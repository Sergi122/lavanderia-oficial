import 'dart:convert';

import 'package:flutter/material.dart';

import '../../../core/contrato/modelos/tipos_prenda.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/color_app_admin.dart';

import '../../../core/marcos/marco_web.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/sesion/auth_repository.dart';
import '../../../core/contrato/datos/apertura_lavanderia_repository.dart';
import '../../../core/contrato/datos/lavanderia_repository.dart';
import '../../../core/contrato/modelos/horario_atencion.dart';
import '../../../core/contrato/modelos/lavanderia.dart';
import '../../../core/widgets/icono_prenda.dart';
import '../datos/validar_precio.dart';

const _catalogoServicios = ['Lavado', 'Secado', 'Planchado', 'Lavado en seco'];

/// Máquinas que puede tener el local, en el orden en que pasa la ropa.
const _catalogoMaquinas = <String, (IconData, String)>{
  'lavando': (Icons.local_laundry_service_outlined, 'Lavadora'),
  'secando': (Icons.cyclone_outlined, 'Secadora'),
  'vapor': (Icons.dry_cleaning_outlined, 'Vapor / lavado en seco'),
  'planchando': (Icons.iron_outlined, 'Plancha de mano'),
  'prensa': (Icons.compress_rounded, 'Prensa'),
};
const _nombresDiasCorto = ['Lun', 'Mar', 'Mié', 'Jue', 'Vie', 'Sáb', 'Dom'];

TimeOfDay? _parseHora(String hhmm) {
  final partes = hhmm.split(':');
  if (partes.length != 2) return null;
  final h = int.tryParse(partes[0]);
  final m = int.tryParse(partes[1]);
  if (h == null || m == null) return null;
  return TimeOfDay(hour: h, minute: m);
}

/// Formato canónico "HH:mm" en 24h, igual para todas las lavanderías sin
/// importar el idioma/configuración regional del celular del admin.
String _formatHora(TimeOfDay hora) =>
    '${hora.hour.toString().padLeft(2, '0')}:${hora.minute.toString().padLeft(2, '0')}';

class _ItemPrecio {
  String nombre;
  String icono;
  final TextEditingController precioCtrl;

  /// RF-13: mensaje de «Precio inválido» que se muestra en la tarjeta.
  String? error;

  _ItemPrecio({
    required this.nombre,
    required this.icono,
    required String precioInicial,
  }) : precioCtrl = TextEditingController(text: precioInicial);
}

class _ResultadoServicio {
  final String nombre;
  final String icono;
  final String precio;
  _ResultadoServicio(this.nombre, this.icono, this.precio);
}

class EditarLavanderiaScreen extends ConsumerWidget {
  const EditarLavanderiaScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appUser = ref.watch(currentAppUserProvider).valueOrNull;
    final lavanderiaId = appUser?.lavanderiaId;

    return MarcoAdmin(
      ruta: '/admin/editar',
      titulo: 'Servicios y precios',
      subtitulo: 'Lo que ven tus clientes al hacer un pedido',
      child: lavanderiaId == null
          ? const Center(child: Text('No tienes una lavandería asignada.'))
          : Consumer(
              builder: (context, ref, _) {
                final lavanderiaAsync = ref.watch(
                  lavanderiaPorIdProvider(lavanderiaId),
                );
                return lavanderiaAsync.when(
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (e, _) => Center(child: Text('Error: $e')),
                  data: (lavanderia) => lavanderia == null
                      ? const Center(
                          child: Text('No se encontró tu lavandería.'),
                        )
                      : _FormularioEdicion(lavanderia: lavanderia),
                );
              },
            ),
    );
  }
}

class _FormularioEdicion extends ConsumerStatefulWidget {
  final Lavanderia lavanderia;
  const _FormularioEdicion({required this.lavanderia});

  @override
  ConsumerState<_FormularioEdicion> createState() => _FormularioEdicionState();
}

class _FormularioEdicionState extends ConsumerState<_FormularioEdicion> {
  late final _servicios = <String>{...widget.lavanderia.servicios};
  late final _maquinas = <String>{...widget.lavanderia.maquinas};
  String? _errorPrecioKg;
  String? _errorDescDocena;
  String? _errorDescMaximo;

  /// Vacío = sin descuento; si hay número, debe estar entre 0 y 100 (BUG-01).
  static String? _errorPorcentaje(String texto) {
    final t = texto.trim().replaceAll(',', '.');
    if (t.isEmpty) return null;
    final v = double.tryParse(t);
    if (v == null || v < 0 || v > 100) return 'Entre 0 y 100';
    return null;
  }

  late final _descripcionCtrl = TextEditingController(
    text: widget.lavanderia.descripcion,
  );
  late final _diasAtencion = <int>{...widget.lavanderia.horarioAtencion.dias};
  late TimeOfDay? _horaApertura = _parseHora(
    widget.lavanderia.horarioAtencion.horaApertura,
  );
  late TimeOfDay? _horaCierre = _parseHora(
    widget.lavanderia.horarioAtencion.horaCierre,
  );
  late final _costoKmExtraCtrl = TextEditingController(
    text: widget.lavanderia.costoKmExtra == 0
        ? ''
        : widget.lavanderia.costoKmExtra.toStringAsFixed(1),
  );
  late final _costoEnvioCtrl = TextEditingController(
    text: widget.lavanderia.costoEnvio.toStringAsFixed(0),
  );
  late final _descuentoPorDocenaCtrl = TextEditingController(
    text: widget.lavanderia.descuentoPorDocena?.toStringAsFixed(0) ?? '',
  );
  late final _descuentoMaximoCtrl = TextEditingController(
    text: widget.lavanderia.descuentoMaximoPorcentaje?.toStringAsFixed(0) ?? '',
  );
  late final _precioKgCtrl = TextEditingController(
    text: widget.lavanderia.precioKg?.toStringAsFixed(0) ?? '',
  );
  late final List<_ItemPrecio> _itemsPrecio = [
    for (final entry in widget.lavanderia.precios.entries)
      _ItemPrecio(
        nombre: entry.key,
        icono: iconoParaPrenda(
          entry.key,
          elegidos: widget.lavanderia.iconosServicios,
        ),
        precioInicial: entry.value.toStringAsFixed(0),
      ),
  ];
  late bool _entregaDomicilio = widget.lavanderia.entregaDomicilio;
  late final String _temaPanel = widget.lavanderia.temaPanel;
  late final String _iconoPanel = widget.lavanderia.iconoPanel;
  late final _fotos = <String>[...widget.lavanderia.fotosBase64];
  bool _guardando = false;

  @override
  void dispose() {
    _descripcionCtrl.dispose();
    _costoEnvioCtrl.dispose();
    _costoKmExtraCtrl.dispose();
    _descuentoPorDocenaCtrl.dispose();
    _descuentoMaximoCtrl.dispose();
    _precioKgCtrl.dispose();
    for (final item in _itemsPrecio) {
      item.precioCtrl.dispose();
    }
    super.dispose();
  }

  Future<void> _agregarServicio() async {
    final resultado = await _mostrarDialogoServicio(context);
    if (resultado == null) return;
    setState(() {
      _itemsPrecio.add(
        _ItemPrecio(
          nombre: resultado.nombre,
          icono: resultado.icono,
          precioInicial: resultado.precio,
        ),
      );
    });
  }

  Future<void> _editarServicio(_ItemPrecio item) async {
    final resultado = await _mostrarDialogoServicio(
      context,
      nombreInicial: item.nombre,
      iconoInicial: item.icono,
      precioInicial: item.precioCtrl.text,
    );
    if (resultado == null) return;
    setState(() {
      item.nombre = resultado.nombre;
      item.icono = resultado.icono;
      item.precioCtrl.text = resultado.precio;
      item.error = null;
    });
  }

  Future<_ResultadoServicio?> _mostrarDialogoServicio(
    BuildContext context, {
    String? nombreInicial,
    String? iconoInicial,
    String? precioInicial,
  }) {
    final nombreCtrl = TextEditingController(text: nombreInicial ?? '');
    final precioCtrl = TextEditingController(text: precioInicial ?? '');
    String? icono = iconoInicial;
    String? errorPrecioDialogo;
    String? errorNombreDialogo;

    return showDialog<_ResultadoServicio>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: Text(
            nombreInicial == null ? 'Nuevo servicio' : 'Editar servicio',
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                InkWell(
                  borderRadius: BorderRadius.circular(40),
                  onTap: () async {
                    final elegido = await _elegirIcono(dialogContext);
                    if (elegido != null) setDialogState(() => icono = elegido);
                  },
                  child: CircleAvatar(
                    radius: 34,
                    backgroundColor: AppTheme.fondo,
                    child: IconoPrenda(
                      icono ?? iconoParaPrenda(nombreCtrl.text),
                      tamano: 50,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Toca para elegir el dibujo',
                  style: TextStyle(fontSize: 11, color: Colors.black54),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: nombreCtrl,
                  textCapitalization: TextCapitalization.sentences,
                  onChanged: (_) {
                    if (errorNombreDialogo != null) {
                      setDialogState(() => errorNombreDialogo = null);
                    }
                  },
                  decoration: InputDecoration(
                    labelText: 'Nombre del servicio',
                    errorText: errorNombreDialogo,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: precioCtrl,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  onChanged: (_) {
                    if (errorPrecioDialogo != null) {
                      setDialogState(() => errorPrecioDialogo = null);
                    }
                  },
                  decoration: InputDecoration(
                    labelText: 'Precio',
                    prefixText: 'Bs ',
                    errorText: errorPrecioDialogo,
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () {
                // dcu09 flujo alterno «Precio inválido»: no se guarda.
                final errNombre = nombreCtrl.text.trim().isEmpty
                    ? 'Escribe el nombre del servicio'
                    : esUnidadDeCobro(nombreCtrl.text)
                    ? 'Escribe un tipo de prenda (ej.: Camisas). El precio por kilo va abajo, en «Precio por kg».'
                    : null;
                final errPrecio = errorPrecio(precioCtrl.text);
                if (errNombre != null || errPrecio != null) {
                  setDialogState(() {
                    errorNombreDialogo = errNombre;
                    errorPrecioDialogo = errPrecio;
                  });
                  return;
                }
                Navigator.pop(
                  dialogContext,
                  _ResultadoServicio(
                    nombreCtrl.text.trim(),
                    icono ?? iconoParaPrenda(nombreCtrl.text.trim()),
                    precioCtrl.text.trim(),
                  ),
                );
              },
              child: const Text('Guardar'),
            ),
          ],
        ),
      ),
    );
  }

  Future<String?> _elegirIcono(BuildContext context) {
    return showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: GridView.count(
          crossAxisCount: 5,
          shrinkWrap: true,
          padding: const EdgeInsets.all(16),
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          children: [
            for (final id in iconosPrenda)
              InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => Navigator.pop(context, id),
                child: Padding(
                  padding: const EdgeInsets.all(6),
                  child: IconoPrenda(id, tamano: 48),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _agregarFotos() async {
    final resultado = await ImagePicker().pickMultiImage(
      maxWidth: 1024,
      imageQuality: 65,
    );
    if (resultado.isEmpty) return;
    for (final f in resultado) {
      if (_fotos.length >= maxFotosLavanderia) break;
      final bytes = await f.readAsBytes();
      if (bytes.length > maxTamanoFotoBytes) continue;
      setState(() => _fotos.add(base64Encode(bytes)));
    }
  }

  /// RF-13: todos los precios deben ser números mayores que 0. Marca el error
  /// en cada campo y devuelve false si hay alguno inválido.
  bool _validarPrecios() {
    var ok = true;
    setState(() {
      for (final item in _itemsPrecio) {
        item.error = item.nombre.trim().isEmpty
            ? null
            : errorPrecio(item.precioCtrl.text);
        if (item.error != null) ok = false;
      }
      _errorPrecioKg = errorPrecioOpcional(_precioKgCtrl.text);
      if (_errorPrecioKg != null) ok = false;
      _errorDescDocena = _errorPorcentaje(_descuentoPorDocenaCtrl.text);
      _errorDescMaximo = _errorPorcentaje(_descuentoMaximoCtrl.text);
      if (_errorDescDocena != null || _errorDescMaximo != null) ok = false;
    });
    return ok;
  }

  Future<void> _guardar() async {
    if (!_validarPrecios()) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Precio o descuento inválido: revisa los campos marcados en '
            'rojo. No se guardó nada.',
          ),
        ),
      );
      return;
    }
    setState(() => _guardando = true);
    try {
      final precios = <String, double>{
        for (final item in _itemsPrecio)
          if (item.nombre.trim().isNotEmpty)
            item.nombre.trim(): leerPrecio(item.precioCtrl.text)!,
      };
      final iconosServicios = <String, String>{
        for (final item in _itemsPrecio)
          if (item.nombre.trim().isNotEmpty) item.nombre.trim(): item.icono,
      };
      await ref
          .read(lavanderiaRepositoryProvider)
          .actualizarLavanderia(
            widget.lavanderia.id,
            servicios: _servicios.toList(),
            maquinas: [
              for (final m in _catalogoMaquinas.keys)
                if (_maquinas.contains(m)) m,
            ],
            precios: precios,
            iconosServicios: iconosServicios,
            descuentoPorDocena: _descuentoPorDocenaCtrl.text.trim().isEmpty
                ? null
                : double.tryParse(
                    _descuentoPorDocenaCtrl.text.trim().replaceAll(',', '.'),
                  ),
            descuentoMaximoPorcentaje: _descuentoMaximoCtrl.text.trim().isEmpty
                ? null
                : double.tryParse(
                    _descuentoMaximoCtrl.text.trim().replaceAll(',', '.'),
                  ),
            precioKg: leerPrecio(_precioKgCtrl.text),
            costoEnvio: double.tryParse(_costoEnvioCtrl.text.trim()) ?? 0,
            costoKmExtra: double.tryParse(_costoKmExtraCtrl.text.trim()) ?? 0,
            entregaDomicilio: _entregaDomicilio,
            fotosBase64: _fotos,
            descripcion: _descripcionCtrl.text.trim(),
            horarioAtencion: HorarioAtencion(
              dias: _diasAtencion.toList()..sort(),
              horaApertura: _horaApertura == null
                  ? ''
                  : _formatHora(_horaApertura!),
              horaCierre: _horaCierre == null ? '' : _formatHora(_horaCierre!),
            ),
            temaPanel: _temaPanel,
            iconoPanel: _iconoPanel,
          );
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Cambios guardados')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Error al guardar: $e')));
      }
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  /// Vista previa en vivo de cómo queda la regla que el admin está
  /// escribiendo ahora mismo: cuánto descuento tendría 1, 2 y 3 docenas.
  String? get _previewDescuentoDocena {
    final porDocena = double.tryParse(_descuentoPorDocenaCtrl.text.trim());
    if (porDocena == null || porDocena <= 0) return null;
    final maximo = double.tryParse(_descuentoMaximoCtrl.text.trim());
    String descuentoEn(int docenas) {
      final calculado = docenas * porDocena;
      final tope = (maximo ?? 100).clamp(0.0, 100.0);
      return calculado.clamp(0.0, tope).toStringAsFixed(0);
    }

    return '1 docena: ${descuentoEn(1)}% · 2 docenas: ${descuentoEn(2)}% · 3 docenas: ${descuentoEn(3)}%';
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const Text(
          'Descripción de tu negocio',
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
        ),
        const SizedBox(height: 8),
        TextFormField(
          controller: _descripcionCtrl,
          maxLines: 3,
          decoration: const InputDecoration(
            hintText: 'Cuéntale a tus clientes qué te hace diferente...',
            alignLabelWithHint: true,
          ),
        ),
        const SizedBox(height: 20),
        const Text(
          'Horario de atención',
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
        ),
        const SizedBox(height: 4),
        const Text(
          'Mismo formato para todas las lavanderías, así el cliente siempre ve las horas igual.',
          style: TextStyle(fontSize: 12, color: Colors.black54),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (var i = 0; i < _nombresDiasCorto.length; i++)
              FilterChip(
                label: Text(_nombresDiasCorto[i]),
                selected: _diasAtencion.contains(i + 1),
                onSelected: (v) => setState(() {
                  if (v) {
                    _diasAtencion.add(i + 1);
                  } else {
                    _diasAtencion.remove(i + 1);
                  }
                }),
              ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                icon: const Icon(Icons.access_time),
                label: Text(
                  _horaApertura == null
                      ? 'Hora de apertura'
                      : _formatHora(_horaApertura!),
                ),
                onPressed: () async {
                  final elegida = await showTimePicker(
                    context: context,
                    initialTime:
                        _horaApertura ?? const TimeOfDay(hour: 8, minute: 0),
                  );
                  if (elegida != null) setState(() => _horaApertura = elegida);
                },
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                icon: const Icon(Icons.access_time_filled),
                label: Text(
                  _horaCierre == null
                      ? 'Hora de cierre'
                      : _formatHora(_horaCierre!),
                ),
                onPressed: () async {
                  final elegida = await showTimePicker(
                    context: context,
                    initialTime:
                        _horaCierre ?? const TimeOfDay(hour: 20, minute: 0),
                  );
                  if (elegida != null) setState(() => _horaCierre = elegida);
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        const Text(
          'Servicios',
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final s in _catalogoServicios)
              FilterChip(
                label: Text(s),
                selected: _servicios.contains(s),
                onSelected: (v) => setState(() {
                  if (v) {
                    _servicios.add(s);
                  } else {
                    _servicios.remove(s);
                  }
                }),
              ),
          ],
        ),
        const SizedBox(height: 20),
        const Text(
          'Máquinas del local',
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
        ),
        const SizedBox(height: 4),
        const Text(
          'Solo estas aparecen en tu lavandería 3D y en el trabajo de tus '
          'empleados (con la prensa también se plancha).',
          style: TextStyle(fontSize: 12, color: Colors.black54),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final MapEntry(key: m, value: (icono, nombre))
                in _catalogoMaquinas.entries)
              FilterChip(
                avatar: Icon(icono, size: 18),
                label: Text(nombre),
                selected: _maquinas.contains(m),
                onSelected: (v) => setState(() {
                  if (v) {
                    _maquinas.add(m);
                  } else if (_maquinas.length > 1) {
                    _maquinas.remove(m); // al menos una máquina
                  }
                }),
              ),
          ],
        ),
        const SizedBox(height: 20),
        const Text(
          'Servicios y precios',
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
        ),
        const SizedBox(height: 4),
        const Text(
          'Crea cada prenda o servicio que ofreces, con su emoji y precio.',
          style: TextStyle(fontSize: 12, color: Colors.black54),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            for (final item in _itemsPrecio)
              _TarjetaServicio(
                item: item,
                onTap: () => _editarServicio(item),
                onEliminar: () => setState(() => _itemsPrecio.remove(item)),
                onCambio: () {
                  if (item.error != null) setState(() => item.error = null);
                },
              ),
            _TarjetaAgregarServicio(onTap: _agregarServicio),
          ],
        ),
        const SizedBox(height: 8),
        const Text(
          'Descuento por volumen: sube por cada docena completa de ropa regular '
          'en el pedido (mezclando tipos, no importa cuáles), hasta un tope.',
          style: TextStyle(fontSize: 12, color: Colors.black54),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: TextFormField(
                controller: _descuentoPorDocenaCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  labelText: '% por docena',
                  errorText: _errorDescDocena,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextFormField(
                controller: _descuentoMaximoCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  labelText: '% máximo (tope)',
                  errorText: _errorDescMaximo,
                ),
              ),
            ),
          ],
        ),
        if (_previewDescuentoDocena != null)
          Padding(
            padding: const EdgeInsets.only(top: 6, left: 4),
            child: Text(
              _previewDescuentoDocena!,
              style: TextStyle(
                color: AppTheme.primary,
                fontWeight: FontWeight.w600,
                fontSize: 12,
              ),
            ),
          ),
        const SizedBox(height: 12),
        TextFormField(
          controller: _precioKgCtrl,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          onChanged: (_) {
            if (_errorPrecioKg != null) setState(() => _errorPrecioKg = null);
          },
          decoration: InputDecoration(
            labelText: 'Precio por kg (Bs, opcional)',
            errorText: _errorPrecioKg,
          ),
        ),
        const SizedBox(height: 12),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Ofrezco recojo a domicilio'),
          value: _entregaDomicilio,
          onChanged: (v) => setState(() => _entregaDomicilio = v),
        ),
        if (_entregaDomicilio)
          TextFormField(
            controller: _costoEnvioCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText:
                  'Costo del recojo (Bs, incluye los primeros '
                  '${Lavanderia.kmIncluidosEnvio.toStringAsFixed(0)} km)',
            ),
          ),
        if (_entregaDomicilio) ...[
          const SizedBox(height: 12),
          TextFormField(
            controller: _costoKmExtraCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              labelText: 'Bs extra por cada km adicional (opcional)',
              helperText: 'Vacío = tarifa fija sin importar la distancia',
            ),
          ),
        ],
        const SizedBox(height: 20),
        Text(
          'Fotos de tu local (${_fotos.length}/$maxFotosLavanderia)',
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
        ),
        const SizedBox(height: 4),
        const Text(
          'Los clientes las ven al elegirte en el mapa.',
          style: TextStyle(fontSize: 12, color: Colors.black54),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: _fotos.length >= maxFotosLavanderia ? null : _agregarFotos,
          icon: const Icon(Icons.photo_library_outlined),
          label: const Text('Agregar foto'),
        ),
        const SizedBox(height: 24),
        const Text(
          'Color de tu app',
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
        ),
        const SizedBox(height: 4),
        const Text(
          'Solo cambia cómo ves TU app de administrador. Se aplica al instante.',
          style: TextStyle(fontSize: 12, color: Colors.black54),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final e in AppTheme.coloresApp.entries)
              Tooltip(
                message: e.key,
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: () async {
                    try {
                      await guardarColorApp(ref, widget.lavanderia.id, e.value);
                    } catch (err) {
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('No se pudo cambiar: $err')),
                      );
                    }
                  },
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: e.value,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: AppTheme.primary == e.value
                            ? Colors.black87
                            : Colors.white,
                        width: 3,
                      ),
                      boxShadow: const [
                        BoxShadow(color: Colors.black26, blurRadius: 4),
                      ],
                    ),
                    child: AppTheme.primary == e.value
                        ? const Icon(Icons.check, color: Colors.white, size: 20)
                        : null,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 24),
        ElevatedButton(
          onPressed: _guardando ? null : _guardar,
          child: _guardando
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Text('Guardar cambios'),
        ),
      ],
    );
  }
}

class _TarjetaServicio extends StatelessWidget {
  final _ItemPrecio item;
  final VoidCallback onTap;
  final VoidCallback onEliminar;
  final VoidCallback onCambio;

  const _TarjetaServicio({
    required this.item,
    required this.onTap,
    required this.onEliminar,
    required this.onCambio,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 148,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest
            .withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Theme.of(context).dividerColor),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              InkWell(
                onTap: onEliminar,
                borderRadius: BorderRadius.circular(12),
                child: const Padding(
                  padding: EdgeInsets.all(2),
                  child: Icon(Icons.close, size: 16, color: Colors.black45),
                ),
              ),
            ],
          ),
          InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconoPrenda(item.icono, tamano: 44),
                const SizedBox(height: 6),
                Text(
                  item.nombre,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          TextFormField(
            controller: item.precioCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            textAlign: TextAlign.center,
            onChanged: (_) => onCambio(),
            decoration: InputDecoration(
              prefixText: 'Bs ',
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(
                vertical: 8,
                horizontal: 4,
              ),
              border: const OutlineInputBorder(),
              errorText: item.error,
              errorMaxLines: 3,
              errorStyle: const TextStyle(fontSize: 10),
            ),
          ),
        ],
      ),
    );
  }
}

class _TarjetaAgregarServicio extends StatelessWidget {
  final VoidCallback onTap;

  const _TarjetaAgregarServicio({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        width: 148,
        height: 140,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: Theme.of(context).dividerColor,
            style: BorderStyle.solid,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.add_circle_outline,
              size: 32,
              color: Theme.of(context).primaryColor,
            ),
            const SizedBox(height: 6),
            const Text(
              'Agregar servicio',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }
}
