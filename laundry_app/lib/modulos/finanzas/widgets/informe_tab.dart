import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../../core/contrato/modelos/lavanderia.dart';
import '../../../core/theme/app_theme.dart';
import '../datos/calculos_finanzas.dart';
import 'finanzas_widgets.dart';

/// Pestaña «Informe» (RF-27): elegir secciones (27.1), descargar el PDF
/// (27.2) o compartirlo (27.3), siempre con el período elegido arriba.
class InformeTab extends StatefulWidget {
  final DatosFinanzas datos;
  final Lavanderia lavanderia;
  const InformeTab({super.key, required this.datos, required this.lavanderia});

  @override
  State<InformeTab> createState() => _InformeTabState();
}

class _InformeTabState extends State<InformeTab> {
  var _categorias = true, _detalle = true, _planilla = true;
  bool _generando = false;

  Future<void> _generar({required bool compartir}) async {
    setState(() => _generando = true);
    try {
      final bytes = await generarInformePdf(
        datos: widget.datos,
        lavanderia: widget.lavanderia,
        categorias: _categorias,
        detalle: _detalle,
        planilla: _planilla,
      );
      final p = widget.datos.periodo;
      final nombre =
          'informe_${widget.lavanderia.nombre.replaceAll(' ', '_')}_'
          '${p.inicio.year}-${p.inicio.month.toString().padLeft(2, '0')}-${p.inicio.day.toString().padLeft(2, '0')}.pdf';
      if (compartir) {
        // Celular: menú de compartir (WhatsApp, Gmail…). Web: descarga el
        // archivo para adjuntarlo.
        await Printing.sharePdf(bytes: bytes, filename: nombre);
      } else {
        await Printing.layoutPdf(onLayout: (_) async => bytes, name: nombre);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se pudo generar el informe: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _generando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.datos;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: BloqueFinanzas(
              titulo: 'Informe en PDF',
              subtitulo:
                  '${d.periodo.nombre} (${d.periodo.rangoTexto}) · balance ${bs(d.balance)}',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    '¿Qué quieres incluir?',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: true,
                    onChanged: null,
                    title: Text('Resumen de ingresos y egresos'),
                    subtitle: Text('Siempre va incluido'),
                  ),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: _categorias,
                    onChanged: (v) => setState(() => _categorias = v ?? false),
                    title: const Text('Gastos por categoría'),
                  ),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: _detalle,
                    onChanged: (v) => setState(() => _detalle = v ?? false),
                    title: const Text('Detalle de gastos día por día'),
                  ),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: _planilla,
                    onChanged: (v) => setState(() => _planilla = v ?? false),
                    title: const Text('Planilla de empleados'),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      SizedBox(
                        height: 48,
                        child: FilledButton.icon(
                          onPressed: _generando
                              ? null
                              : () => _generar(compartir: false),
                          icon: _generando
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.download),
                          label: Text(
                            _generando ? 'Generando…' : 'Descargar PDF',
                          ),
                        ),
                      ),
                      SizedBox(
                        height: 48,
                        child: OutlinedButton.icon(
                          onPressed: _generando
                              ? null
                              : () => _generar(compartir: true),
                          icon: const Icon(Icons.share_outlined),
                          label: const Text('Compartir / enviar'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Icon(
                        Icons.info_outline,
                        size: 16,
                        color: AppTheme.primary,
                      ),
                      SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Para otro período, cámbialo arriba antes de descargar.',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: Colors.black54,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// La fuente estándar del PDF no trae rayas largas: se cambian por guiones.
String _pdf(String s) => s.replaceAll('–', '-').replaceAll('—', '-');

Future<Uint8List> generarInformePdf({
  required DatosFinanzas datos,
  required Lavanderia lavanderia,
  bool categorias = true,
  bool detalle = true,
  bool planilla = true,
}) {
  final d = datos;
  final doc = pw.Document();
  final ahora = DateTime.now();

  pw.TableRow fila(List<String> celdas, {bool encabezado = false}) =>
      pw.TableRow(
        decoration: encabezado
            ? const pw.BoxDecoration(color: PdfColors.grey200)
            : null,
        children: [
          for (final c in celdas)
            pw.Padding(
              padding: const pw.EdgeInsets.all(6),
              child: pw.Text(
                _pdf(c),
                style: pw.TextStyle(
                  fontSize: 10,
                  fontWeight: encabezado ? pw.FontWeight.bold : null,
                ),
              ),
            ),
        ],
      );

  pw.TableRow resumen(String t, double v, PdfColor color) => pw.TableRow(
    children: [
      pw.Padding(
        padding: const pw.EdgeInsets.all(8),
        child: pw.Text(t, style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
      ),
      pw.Padding(
        padding: const pw.EdgeInsets.all(8),
        child: pw.Text(
          bs(v),
          style: pw.TextStyle(color: color, fontWeight: pw.FontWeight.bold),
        ),
      ),
    ],
  );

  pw.Widget titulo(String t) => pw.Padding(
    padding: const pw.EdgeInsets.only(top: 22, bottom: 6),
    child: pw.Text(
      t,
      style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold),
    ),
  );

  pw.Widget nada(String t) => pw.Text(
    t,
    style: const pw.TextStyle(color: PdfColors.grey700, fontSize: 10),
  );

  final borde = pw.TableBorder.all(color: PdfColors.grey400);

  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      build: (_) => [
        pw.Text(
          _pdf(lavanderia.nombre),
          style: pw.TextStyle(fontSize: 22, fontWeight: pw.FontWeight.bold),
        ),
        pw.Text(
          _pdf(lavanderia.direccion),
          style: const pw.TextStyle(fontSize: 11),
        ),
        pw.SizedBox(height: 16),
        pw.Text(
          'Informe financiero',
          style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold),
        ),
        pw.Text(
          _pdf(
            'Período: ${d.periodo.nombre} (${fechaLarga(d.periodo.inicio)} - ${fechaLarga(d.periodo.fin)})',
          ),
          style: const pw.TextStyle(fontSize: 11),
        ),
        pw.Text(
          'Generado: ${fechaLarga(ahora)}',
          style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700),
        ),
        pw.SizedBox(height: 16),
        pw.Table(
          border: borde,
          columnWidths: const {
            0: pw.FlexColumnWidth(3),
            1: pw.FlexColumnWidth(2),
          },
          children: [
            resumen(
              'Ingresos (pedidos cobrados)',
              d.ingresos,
              PdfColors.green800,
            ),
            resumen('Gastos registrados', d.totalGastos, PdfColors.red800),
            resumen(
              'Planilla del período',
              d.planillaPeriodo,
              PdfColors.red800,
            ),
            resumen('Egresos totales', d.egresos, PdfColors.red800),
            resumen(
              'Balance neto',
              d.balance,
              d.balance >= 0 ? PdfColors.green800 : PdfColors.red800,
            ),
          ],
        ),
        if (categorias) ...[
          titulo('Gastos por categoría'),
          if (d.porCategoria.isEmpty)
            nada('No hubo egresos en este período.')
          else
            pw.Table(
              border: borde,
              columnWidths: const {
                0: pw.FlexColumnWidth(3),
                1: pw.FlexColumnWidth(2),
                2: pw.FlexColumnWidth(1),
              },
              children: [
                fila(['Categoría', 'Total', '%'], encabezado: true),
                for (final f in d.porCategoria)
                  fila([
                    f.nombre,
                    bs(f.monto),
                    '${(f.monto / d.egresos * 100).round()} %',
                  ]),
              ],
            ),
        ],
        if (detalle) ...[
          titulo('Detalle de gastos día por día'),
          if (d.gastos.isEmpty)
            nada('Aún no se registraron gastos en este período.')
          else
            pw.Table(
              border: borde,
              columnWidths: const {
                0: pw.FlexColumnWidth(2),
                1: pw.FlexColumnWidth(2),
                2: pw.FlexColumnWidth(3),
                3: pw.FlexColumnWidth(2),
              },
              children: [
                fila([
                  'Fecha',
                  'Categoría',
                  'Descripción',
                  'Monto',
                ], encabezado: true),
                for (final e in d.gastos.reversed)
                  fila([
                    e.fecha == null ? '-' : fechaLarga(e.fecha!),
                    categoriaDe(e.descripcion),
                    detalleDe(e.descripcion),
                    bs(e.monto),
                  ]),
              ],
            ),
        ],
        if (planilla) ...[
          titulo(
            'Planilla (sueldos de ${d.periodo.dias} día(s), mes de 30 días)',
          ),
          if (d.planilla.isEmpty)
            nada('Sin empleados en el equipo.')
          else
            pw.Table(
              border: borde,
              columnWidths: const {
                0: pw.FlexColumnWidth(3),
                1: pw.FlexColumnWidth(2),
                2: pw.FlexColumnWidth(2),
              },
              children: [
                fila([
                  'Empleado',
                  'Salario mensual',
                  'Del período',
                ], encabezado: true),
                for (final l in d.planilla)
                  fila([
                    l.empleado.nombre,
                    l.salarioMensual == null
                        ? 'Sin definir'
                        : bs(l.salarioMensual!),
                    bs(l.delPeriodo),
                  ]),
                fila([
                  'Total',
                  bs(d.planillaMensual),
                  bs(d.planillaPeriodo),
                ], encabezado: true),
              ],
            ),
        ],
      ],
    ),
  );
  return doc.save();
}
