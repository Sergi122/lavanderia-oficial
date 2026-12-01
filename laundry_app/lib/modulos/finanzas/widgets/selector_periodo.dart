import 'package:flutter/material.dart';

import '../datos/calculos_finanzas.dart';

/// Selector de período fijo bajo el menú: vale para las 4 pestañas.
class SelectorPeriodo extends StatelessWidget {
  final Periodo periodo;
  final void Function(TipoPeriodo tipo, DateTimeRange? rango) onCambio;
  const SelectorPeriodo({
    super.key,
    required this.periodo,
    required this.onCambio,
  });

  Future<void> _elegirRango(BuildContext context) async {
    final hoy = DateTime.now();
    final r = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: hoy,
      initialDateRange: DateTimeRange(
        start: periodo.inicio,
        end: periodo.fin.isAfter(hoy) ? hoy : periodo.fin,
      ),
      helpText: 'Elige desde y hasta qué día',
      saveText: 'Listo',
    );
    if (r != null) onCambio(TipoPeriodo.calendario, r);
  }

  @override
  Widget build(BuildContext context) {
    final selector = SegmentedButton<TipoPeriodo>(
      showSelectedIcon: false,
      style: SegmentedButton.styleFrom(minimumSize: const Size(0, 48)),
      segments: const [
        ButtonSegment(value: TipoPeriodo.semana, label: Text('7 días')),
        ButtonSegment(value: TipoPeriodo.mes, label: Text('Mes')),
        ButtonSegment(value: TipoPeriodo.ano, label: Text('Año')),
        ButtonSegment(
          value: TipoPeriodo.calendario,
          tooltip: 'Elegir fechas',
          label: Icon(Icons.calendar_month_outlined, size: 20),
        ),
      ],
      selected: {periodo.tipo},
      onSelectionChanged: (v) {
        if (v.first == TipoPeriodo.calendario) {
          _elegirRango(context);
        } else {
          onCambio(v.first, null);
        }
      },
    );
    final etiqueta = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.event_outlined, size: 18, color: Colors.black54),
        const SizedBox(width: 6),
        Text(
          '${periodo.nombre}: ${periodo.rangoTexto}',
          style: const TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
            color: Colors.black87,
          ),
        ),
      ],
    );
    return LayoutBuilder(
      builder: (context, c) => c.maxWidth >= 620
          ? Row(children: [selector, const SizedBox(width: 16), etiqueta])
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: selector,
                ),
                const SizedBox(height: 6),
                etiqueta,
              ],
            ),
    );
  }
}
