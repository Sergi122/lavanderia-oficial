import 'package:flutter/material.dart';

import '../../../core/contrato/modelos/pedido.dart';
import '../../../core/theme/app_theme.dart';
import '../datos/calculos_finanzas.dart';
import '../datos/finanzas_repository.dart';
import 'finanzas_widgets.dart';

/// Pestaña «Resumen» (RF-26, RF-23, RF-25): balance, 3 números, gráfico por
/// día con detalle al tocar, y «Salud del negocio» compacta al final.
class ResumenTab extends StatelessWidget {
  final DatosFinanzas datos;
  const ResumenTab({super.key, required this.datos});

  @override
  Widget build(BuildContext context) {
    final d = datos;
    final balance = TarjetaBalance(
      balance: d.balance,
      ingresos: d.ingresos,
      egresos: d.egresos,
      variacion: d.variacion,
      periodo: d.periodo.rangoTexto,
    );
    final indicadores = _Indicadores(
      items: [
        (
          'Pedidos cobrados',
          '${d.cobrados.length}',
          Icons.receipt_long_outlined,
        ),
        (
          'Ticket promedio',
          d.ticketPromedio == null ? '—' : bs(d.ticketPromedio!),
          Icons.shopping_bag_outlined,
        ),
        ('Por cobrar', bs(d.porCobrar), Icons.hourglass_bottom_rounded),
      ],
    );
    final serie = d.serie;
    final grafico = BloqueFinanzas(
      titulo: 'Ingresos vs. egresos',
      subtitulo: 'Toca una barra para ver el detalle de ese día',
      child: GraficoIngresosEgresos(
        puntos: [
          for (final p in serie) PuntoSerie(p.etiqueta, p.ingresos, p.egresos),
        ],
        onDetalle: (i) => _verDetalle(context, i, serie[i]),
      ),
    );

    return LayoutBuilder(
      builder: (context, c) {
        final ancho = c.maxWidth >= 900;
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            if (ancho)
              // Sin IntrinsicHeight: los LayoutBuilder internos no lo admiten.
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 3, child: balance),
                  const SizedBox(width: 14),
                  Expanded(flex: 2, child: indicadores),
                ],
              )
            else ...[
              balance,
              const SizedBox(height: 12),
              indicadores,
            ],
            const SizedBox(height: 16),
            BloqueFinanzas(
              titulo: 'De dónde entra y en qué se va',
              subtitulo: '${d.periodo.nombre} · ${d.periodo.rangoTexto}',
              child: TablaResumenPeriodo(
                entradas: [
                  for (final f in d.entradas) (f.nombre, f.monto, f.icono),
                ],
                salidas: [
                  for (final f in d.porCategoria) (f.nombre, f.monto, f.icono),
                ],
              ),
            ),
            const SizedBox(height: 16),
            grafico,
            const SizedBox(height: 16),
            _SaludCompacta(datos: d),
          ],
        );
      },
    );
  }

  /// RF-26.3: lo que entró y salió en la barra tocada.
  void _verDetalle(BuildContext context, int i, PuntoDia punto) {
    final p = datos.periodo;
    late final bool Function(DateTime?) enTramo;
    late final String titulo;
    if (p.tipo == TipoPeriodo.ano) {
      final m = p.inicio.month + i;
      enTramo = (f) => f != null && f.month == m;
      titulo = 'Detalle de ${punto.etiqueta}';
    } else if (p.dias == 1) {
      final h = 6 + i * 2;
      enTramo = (f) => f != null && f.hour >= h && f.hour < h + 2;
      titulo = 'Detalle de ${h}h a ${h + 2}h';
    } else {
      final dia = DateTime(p.inicio.year, p.inicio.month, p.inicio.day + i);
      enTramo = (f) =>
          f != null &&
          f.year == dia.year &&
          f.month == dia.month &&
          f.day == dia.day;
      titulo = 'Detalle del ${fechaLarga(dia)}';
    }
    final pedidos = datos.cobrados.where((x) => enTramo(x.creadoEn)).toList();
    final gastos = datos.gastos.where((e) => enTramo(e.fecha)).toList();
    final planilla = punto.egresos - gastos.fold(0.0, (a, e) => a + e.monto);

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (c) => _DetalleDia(
        titulo: titulo,
        punto: punto,
        pedidos: pedidos,
        gastos: gastos,
        planilla: planilla,
      ),
    );
  }
}

class _DetalleDia extends StatelessWidget {
  final String titulo;
  final PuntoDia punto;
  final List<Pedido> pedidos;
  final List<Egreso> gastos;
  final double planilla;
  const _DetalleDia({
    required this.titulo,
    required this.punto,
    required this.pedidos,
    required this.gastos,
    required this.planilla,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.75,
        ),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          children: [
            Text(
              titulo,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(child: _Total('Entró', punto.ingresos, colIngreso)),
                const SizedBox(width: 10),
                Expanded(child: _Total('Salió', punto.egresos, colEgreso)),
              ],
            ),
            const SizedBox(height: 16),
            ListaMovimientos(
              vacio: 'Ese día no hubo cobros ni gastos registrados.',
              items: [
                for (final x in pedidos)
                  Movimiento(
                    'Pedido · ${x.totalPrendas} prendas',
                    x.clienteNombre.isNotEmpty ? x.clienteNombre : 'Cobrado',
                    x.costoTotal,
                    x.creadoEn,
                  ),
                for (final e in gastos)
                  Movimiento(
                    categoriaDe(e.descripcion),
                    detalleDe(e.descripcion),
                    -e.monto,
                    e.fecha,
                    adjuntoBase64: e.facturaBase64,
                  ),
              ],
            ),
            if (planilla > 0.004)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  'Incluye ${bs(planilla)} de planilla (los sueldos repartidos por día).',
                  style: const TextStyle(color: Colors.black54, fontSize: 13),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Total extends StatelessWidget {
  final String texto;
  final double monto;
  final Color color;
  const _Total(this.texto, this.monto, this.color);

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(14),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(texto, style: const TextStyle(color: Colors.black54)),
        Text(
          bs(monto),
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: color,
          ),
        ),
      ],
    ),
  );
}

/// Tres tarjetas pequeñas: en fila si hay espacio, apiladas en el celular.
class _Indicadores extends StatelessWidget {
  final List<(String, String, IconData)> items;
  const _Indicadores({required this.items});

  @override
  Widget build(BuildContext context) {
    Widget tarjeta((String, String, IconData) it) => Container(
      constraints: const BoxConstraints(minHeight: 56),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.primary.withValues(alpha: 0.12)),
      ),
      child: Row(
        children: [
          Icon(it.$3, size: 22, color: AppTheme.primary),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              it.$1,
              style: const TextStyle(fontSize: 14, color: Colors.black87),
            ),
          ),
          Text(
            it.$2,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
    return LayoutBuilder(
      builder: (context, c) {
        // Al lado del balance (web) o en el celular: una debajo de otra.
        final apiladas = c.maxWidth < 700;
        if (apiladas) {
          return Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (var i = 0; i < items.length; i++) ...[
                if (i > 0) const SizedBox(height: 8),
                tarjeta(items[i]),
              ],
            ],
          );
        }
        return Row(
          children: [
            for (var i = 0; i < items.length; i++) ...[
              if (i > 0) const SizedBox(width: 10),
              Expanded(child: tarjeta(items[i])),
            ],
          ],
        );
      },
    );
  }
}

/// «Salud del negocio» al final y cerrada: se abre solo si el dueño quiere.
class _SaludCompacta extends StatelessWidget {
  final DatosFinanzas datos;
  const _SaludCompacta({required this.datos});

  @override
  Widget build(BuildContext context) {
    final d = datos;
    final cobertura = d.cobertura;
    final peso = d.pesoPlanilla;
    final recurrentes = d.clientesRecurrentes;
    final proyeccion = d.proyeccionMes(DateTime.now());
    final items = [
      IndicadorSalud(
        'Cobertura de egresos',
        '${cobertura.toStringAsFixed(0)} %',
        cobertura >= 100
            ? 'Lo que entra ya cubre todo lo que gastas.'
            : 'Te faltan ${bs(d.egresos - d.ingresos)} para no perder.',
        Icons.balance_outlined,
        cobertura >= 100 ? colIngreso : Colors.orange.shade800,
      ),
      IndicadorSalud(
        'Sueldos / ingresos',
        peso == null ? '—' : '${peso.toStringAsFixed(0)} %',
        peso == null
            ? 'Aún sin ingresos.'
            : peso <= 35
            ? 'Sueldos en un nivel sano (hasta 35 %).'
            : 'Los sueldos pesan mucho en lo que entra.',
        Icons.groups_outlined,
        peso == null || peso <= 35 ? AppTheme.primary : colEgreso,
      ),
      IndicadorSalud(
        'Clientes que vuelven',
        recurrentes == null ? '—' : '${recurrentes.toStringAsFixed(0)} %',
        recurrentes == null
            ? 'Sin pedidos cobrados.'
            : 'Clientes que pidieron más de una vez.',
        Icons.repeat_rounded,
        const Color(0xFF6D28D9),
      ),
      IndicadorSalud(
        'Cierre estimado del mes',
        proyeccion == null ? '—' : bs(proyeccion),
        proyeccion == null
            ? 'Se ve en «Mes» desde el día 3.'
            : 'Si sigues a este ritmo.',
        Icons.trending_up_rounded,
        AppTheme.secondary,
      ),
    ];
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.primary.withValues(alpha: 0.10)),
      ),
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        leading: const Icon(Icons.monitor_heart_outlined),
        title: const Text(
          'Salud del negocio',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: const Text('Cuatro números para decidir rápido'),
        shape: const Border(),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        children: [RejillaSalud(items: items)],
      ),
    );
  }
}
