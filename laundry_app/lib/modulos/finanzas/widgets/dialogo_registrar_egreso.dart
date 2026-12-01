import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/theme/app_theme.dart';
import '../datos/calculos_finanzas.dart';

/// Lo que devuelve el diálogo «Registrar egreso» (RF-24) al guardar.
class NuevoEgreso {
  final String descripcion; // «Categoría — detalle»
  final double monto;
  final DateTime? fecha; // null = hoy (hora del servidor)
  final String facturaBase64;
  const NuevoEgreso(
    this.descripcion,
    this.monto,
    this.fecha,
    this.facturaBase64,
  );
}

Future<NuevoEgreso?> mostrarDialogoRegistrarEgreso(BuildContext context) =>
    showDialog<NuevoEgreso>(
      context: context,
      builder: (_) => const DialogoRegistrarEgreso(),
    );

class DialogoRegistrarEgreso extends StatefulWidget {
  const DialogoRegistrarEgreso({super.key});

  @override
  State<DialogoRegistrarEgreso> createState() => _DialogoRegistrarEgresoState();
}

class _DialogoRegistrarEgresoState extends State<DialogoRegistrarEgreso> {
  String _categoria = categoriasGasto.first.$1;
  final _descripcion = TextEditingController();
  final _monto = TextEditingController();
  DateTime _fecha = DateTime.now();
  String _factura = '';
  String? _errorMonto;
  String? _errorDescripcion;

  @override
  void dispose() {
    _descripcion.dispose();
    _monto.dispose();
    super.dispose();
  }

  Future<void> _elegirFecha() async {
    final hoy = DateTime.now();
    final f = await showDatePicker(
      context: context,
      initialDate: _fecha,
      firstDate: DateTime(hoy.year - 1),
      lastDate: hoy,
    );
    if (f != null) setState(() => _fecha = f);
  }

  Future<void> _adjuntar() async {
    final foto = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 1000,
      imageQuality: 60,
    );
    if (foto == null) return;
    final bytes = await foto.readAsBytes();
    setState(() => _factura = base64Encode(bytes));
  }

  void _guardar() {
    final errMonto = validarMonto(_monto.text);
    final errDesc = _categoria == 'Otro' && _descripcion.text.trim().isEmpty
        ? 'Cuenta en qué se gastó.'
        : null;
    setState(() {
      _errorMonto = errMonto;
      _errorDescripcion = errDesc;
    });
    if (errMonto != null || errDesc != null) return; // el diálogo sigue abierto
    final hoy = DateTime.now();
    final esHoy =
        _fecha.year == hoy.year &&
        _fecha.month == hoy.month &&
        _fecha.day == hoy.day;
    Navigator.of(context).pop(
      NuevoEgreso(
        componerDescripcion(_categoria, _descripcion.text),
        leerMonto(_monto.text)!,
        // Un día pasado se guarda a mediodía para que no cambie de día por zona horaria.
        esHoy ? null : DateTime(_fecha.year, _fecha.month, _fecha.day, 12),
        _factura,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Registrar egreso'),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Categoría',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final (nombre, icono) in categoriasGasto)
                    ChoiceChip(
                      avatar: Icon(icono, size: 18, color: AppTheme.primary),
                      label: Text(nombre),
                      selected: _categoria == nombre,
                      materialTapTargetSize: MaterialTapTargetSize.padded,
                      onSelected: (_) => setState(() => _categoria = nombre),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _descripcion,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  labelText: _categoria == 'Otro'
                      ? 'Descripción'
                      : 'Descripción (opcional)',
                  hintText: 'Ej. factura de octubre',
                  errorText: _errorDescripcion,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                key: const Key('montoEgreso'),
                controller: _monto,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: 'Monto (Bs)',
                  prefixText: 'Bs ',
                  errorText: _errorMonto,
                ),
                onChanged: (_) {
                  if (_errorMonto != null) setState(() => _errorMonto = null);
                },
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: OutlinedButton.icon(
                  onPressed: _elegirFecha,
                  icon: const Icon(Icons.calendar_today, size: 18),
                  label: Text('Fecha: ${fechaLarga(_fecha)}'),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: OutlinedButton.icon(
                  onPressed: _adjuntar,
                  icon: Icon(
                    _factura.isEmpty ? Icons.upload_file : Icons.check_circle,
                    size: 18,
                  ),
                  label: Text(
                    _factura.isEmpty
                        ? 'Adjuntar factura (opcional)'
                        : 'Factura adjunta · cambiar',
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          key: const Key('guardarEgreso'),
          onPressed: _guardar,
          child: const Text('Guardar egreso'),
        ),
      ],
    );
  }
}
