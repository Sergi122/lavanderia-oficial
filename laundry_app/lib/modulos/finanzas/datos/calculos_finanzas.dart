import 'package:flutter/material.dart';

import '../../../core/contrato/modelos/app_user.dart';
import '../../../core/contrato/modelos/pedido.dart';
import 'finanzas_repository.dart';

/// Cálculos de Finanzas separados de la pantalla, para poder probarlos sin
/// dibujar nada. Las reglas son las de siempre:
///   ingresos = pedidos entregados (cobrados) del período;
///   egresos  = gastos registrados + planilla prorrateada al período.

/// Categorías de gasto (RF-24). El gasto se guarda en `descripcion` como
/// «Categoría — detalle»; la categoría se reconoce por el comienzo del texto,
/// así los gastos viejos («Detergente / jabón», «Electricidad») siguen
/// agrupándose igual sin agregar campos en Firestore.
const categoriasGasto = <(String, IconData)>[
  ('Electricidad', Icons.bolt_outlined),
  ('Agua', Icons.water_drop_outlined),
  ('Detergente', Icons.soap_outlined),
  ('Suavizante', Icons.local_laundry_service_outlined),
  ('Mantenimiento de lavadora', Icons.build_outlined),
  ('Otro', Icons.receipt_long_outlined),
];

const separadorCategoria = ' — ';

String categoriaDe(String descripcion) {
  final d = descripcion.toLowerCase();
  for (final (nombre, _) in categoriasGasto) {
    if (nombre != 'Otro' && d.startsWith(nombre.toLowerCase())) return nombre;
  }
  return 'Otro';
}

/// Texto que se guarda: «Electricidad — factura de octubre». Si no hay
/// detalle, solo la categoría; si es «Otro», solo el detalle.
String componerDescripcion(String categoria, String detalle) {
  final d = detalle.trim();
  if (categoria == 'Otro') return d.isEmpty ? 'Otro' : d;
  return d.isEmpty ? categoria : '$categoria$separadorCategoria$d';
}

/// Lo que va después de la categoría (para mostrar en la lista).
String detalleDe(String descripcion) {
  final i = descripcion.indexOf(separadorCategoria);
  if (i >= 0) return descripcion.substring(i + separadorCategoria.length);
  return categoriaDe(descripcion) == 'Otro' ? descripcion : '';
}

/// Valida el monto escrito en el diálogo. Devuelve el mensaje de error, o
/// null si está bien. Acepta coma o punto decimal.
String? validarMonto(String texto) {
  final t = texto.trim();
  if (t.isEmpty) return 'Escribe el monto.';
  final v = leerMonto(t);
  if (v == null) return 'Escribe solo números (ej. 150 o 150,50).';
  if (v <= 0) return 'El monto debe ser mayor que cero.';
  return null;
}

double? leerMonto(String texto) =>
    double.tryParse(texto.trim().replaceAll(' ', '').replaceAll(',', '.'));

/// Salario mensual llevado a los días del período (mes contable de 30 días).
double prorratear(double salarioMensual, int dias) =>
    salarioMensual * dias / 30;

// ───────────────────────────── Período ─────────────────────────────

enum TipoPeriodo { semana, mes, ano, calendario }

String fechaCorta(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';

String fechaLarga(DateTime d) => '${fechaCorta(d)}/${d.year}';

class Periodo {
  final TipoPeriodo tipo;
  final DateTime inicio; // 00:00 del primer día
  final DateTime fin; // 23:59:59 del último día

  const Periodo._(this.tipo, this.inicio, this.fin);

  /// [elegido] solo se usa con [TipoPeriodo.calendario].
  factory Periodo.de(
    TipoPeriodo tipo, {
    DateTime? hoy,
    DateTimeRange? elegido,
  }) {
    final a = hoy ?? DateTime.now();
    final finHoy = DateTime(a.year, a.month, a.day, 23, 59, 59);
    switch (tipo) {
      case TipoPeriodo.semana:
        return Periodo._(tipo, DateTime(a.year, a.month, a.day - 6), finHoy);
      case TipoPeriodo.mes:
        return Periodo._(tipo, DateTime(a.year, a.month, 1), finHoy);
      case TipoPeriodo.ano:
        return Periodo._(tipo, DateTime(a.year, 1, 1), finHoy);
      case TipoPeriodo.calendario:
        final r = elegido ?? DateTimeRange(start: a, end: a);
        final s = r.start, e = r.end;
        return Periodo._(
          tipo,
          DateTime(s.year, s.month, s.day),
          DateTime(e.year, e.month, e.day, 23, 59, 59),
        );
    }
  }

  int get dias =>
      DateTime(
        fin.year,
        fin.month,
        fin.day,
      ).difference(DateTime(inicio.year, inicio.month, inicio.day)).inDays +
      1;

  bool contiene(DateTime? f) =>
      f != null && !f.isBefore(inicio) && !f.isAfter(fin);

  /// «16/11 – 22/11» (o un solo día «22/11/2026»).
  String get rangoTexto => dias == 1
      ? fechaLarga(inicio)
      : inicio.year == fin.year
      ? '${fechaCorta(inicio)} – ${fechaCorta(fin)}'
      : '${fechaLarga(inicio)} – ${fechaLarga(fin)}';

  String get nombre => switch (tipo) {
    TipoPeriodo.semana => 'Últimos 7 días',
    TipoPeriodo.mes => 'Este mes',
    TipoPeriodo.ano => 'Este año',
    TipoPeriodo.calendario => dias == 1 ? 'Un día' : 'Rango elegido',
  };

  /// Mismo largo justo antes (para comparar el balance).
  Periodo get anterior {
    final finPrev = inicio.subtract(const Duration(seconds: 1));
    final iniPrev = DateTime(
      finPrev.year,
      finPrev.month,
      finPrev.day - (dias - 1),
    );
    return Periodo._(tipo, iniPrev, finPrev);
  }
}

// ───────────────────────────── Datos ─────────────────────────────

class FilaMonto {
  final String nombre;
  final double monto;
  final IconData icono;
  const FilaMonto(this.nombre, this.monto, this.icono);
}

class PuntoDia {
  final String etiqueta;
  final double ingresos;
  final double egresos;
  const PuntoDia(this.etiqueta, this.ingresos, this.egresos);
}

class LineaPlanilla {
  final AppUser empleado;
  final double? salarioMensual; // null = sin definir
  final double delPeriodo;
  const LineaPlanilla(this.empleado, this.salarioMensual, this.delPeriodo);
}

class DatosFinanzas {
  final Periodo periodo;
  final List<Pedido> cobrados;
  final double ingresos;
  final double porCobrar;
  final List<Egreso> gastos; // del período, más nuevos primero
  final double totalGastos;
  final List<LineaPlanilla> planilla;
  final double planillaMensual;
  final double planillaPeriodo;
  final double balanceAnterior;
  final bool hayPeriodoAnterior;

  DatosFinanzas._({
    required this.periodo,
    required this.cobrados,
    required this.ingresos,
    required this.porCobrar,
    required this.gastos,
    required this.totalGastos,
    required this.planilla,
    required this.planillaMensual,
    required this.planillaPeriodo,
    required this.balanceAnterior,
    required this.hayPeriodoAnterior,
  });

  factory DatosFinanzas.calcular({
    required Periodo periodo,
    required List<Pedido> pedidos,
    required List<Egreso> egresos,
    required List<AppUser> equipo,
  }) {
    bool cobrado(Pedido p) => p.estado == EstadoPedido.entregado;
    final cobrados = [
      for (final p in pedidos)
        if (cobrado(p) && periodo.contiene(p.creadoEn)) p,
    ];
    final porCobrar = pedidos
        .where((p) => !cobrado(p) && periodo.contiene(p.creadoEn))
        .fold(0.0, (a, p) => a + p.costoTotal);
    final gastos =
        [
          for (final e in egresos)
            if (periodo.contiene(e.fecha)) e,
        ]..sort(
          (x, y) =>
              (y.fecha ?? DateTime(2000)).compareTo(x.fecha ?? DateTime(2000)),
        );
    final planillaMensual = equipo.fold(
      0.0,
      (a, e) => a + (e.salarioEmpleado ?? 0),
    );
    final lineas = [
      for (final e in equipo)
        LineaPlanilla(
          e,
          e.salarioEmpleado,
          prorratear(e.salarioEmpleado ?? 0, periodo.dias),
        ),
    ]..sort((a, b) => b.delPeriodo.compareTo(a.delPeriodo));

    final prev = periodo.anterior;
    final ingPrev = pedidos
        .where((p) => cobrado(p) && prev.contiene(p.creadoEn))
        .fold(0.0, (a, p) => a + p.costoTotal);
    final gasPrev = egresos
        .where((e) => prev.contiene(e.fecha))
        .fold(0.0, (a, e) => a + e.monto);
    final hayPrev =
        ingPrev > 0 ||
        gasPrev > 0 ||
        pedidos.any((p) => prev.contiene(p.creadoEn));

    return DatosFinanzas._(
      periodo: periodo,
      cobrados: cobrados,
      ingresos: cobrados.fold(0.0, (a, p) => a + p.costoTotal),
      porCobrar: porCobrar,
      gastos: gastos,
      totalGastos: gastos.fold(0.0, (a, e) => a + e.monto),
      planilla: lineas,
      planillaMensual: planillaMensual,
      planillaPeriodo: prorratear(planillaMensual, periodo.dias),
      balanceAnterior:
          ingPrev - gasPrev - prorratear(planillaMensual, prev.dias),
      hayPeriodoAnterior: hayPrev,
    );
  }

  double get egresos => totalGastos + planillaPeriodo;
  double get balance => ingresos - egresos;

  double? get ticketPromedio =>
      cobrados.isEmpty ? null : ingresos / cobrados.length;

  bool get faltanSalarios => planilla.any((l) => l.salarioMensual == null);

  /// Variación del balance contra el período anterior, en %. Null si no hay
  /// con qué comparar.
  double? get variacion {
    if (!hayPeriodoAnterior || balanceAnterior.abs() < 1) return null;
    return (balance - balanceAnterior) / balanceAnterior.abs() * 100;
  }

  /// RF-26.2: egresos por categoría; la planilla es una categoría más.
  List<FilaMonto> get porCategoria {
    final acum = <String, double>{};
    for (final e in gastos) {
      final c = categoriaDe(e.descripcion);
      acum[c] = (acum[c] ?? 0) + e.monto;
    }
    if (planillaPeriodo > 0) acum['Planilla'] = planillaPeriodo;
    final iconos = {for (final (n, i) in categoriasGasto) n: i};
    return [
      for (final en in acum.entries)
        FilaMonto(
          en.key,
          en.value,
          en.key == 'Planilla'
              ? Icons.groups_outlined
              : iconos[en.key] ?? Icons.receipt_long_outlined,
        ),
    ]..sort((a, b) => b.monto.compareTo(a.monto));
  }

  /// De dónde entra el dinero: lavado en local, lavado con recojo y envíos.
  List<FilaMonto> get entradas {
    double local = 0, domicilio = 0, envios = 0;
    for (final p in cobrados) {
      if (p.tipoEntrega == TipoEntrega.recojoDomicilio) {
        domicilio += p.costoPrendas;
      } else {
        local += p.costoPrendas;
      }
      envios += p.costoEnvio;
    }
    return [
      if (local > 0)
        FilaMonto(
          'Lavado · cliente en el local',
          local,
          Icons.storefront_outlined,
        ),
      if (domicilio > 0)
        FilaMonto(
          'Lavado · recojo a domicilio',
          domicilio,
          Icons.home_outlined,
        ),
      if (envios > 0)
        FilaMonto('Cobro de envíos', envios, Icons.two_wheeler_outlined),
    ]..sort((a, b) => b.monto.compareTo(a.monto));
  }

  /// RF-26.3: ingresos y egresos por día (por mes en «Año»; por franja de
  /// horas si el período es un solo día).
  List<PuntoDia> get serie {
    const meses = [
      'Ene',
      'Feb',
      'Mar',
      'Abr',
      'May',
      'Jun',
      'Jul',
      'Ago',
      'Sep',
      'Oct',
      'Nov',
      'Dic',
    ];
    final p = periodo;
    if (p.tipo == TipoPeriodo.ano) {
      return [
        for (var m = p.inicio.month; m <= p.fin.month; m++)
          PuntoDia(
            meses[m - 1],
            cobrados
                .where((x) => x.creadoEn!.month == m)
                .fold(0.0, (a, x) => a + x.costoTotal),
            gastos
                    .where((e) => e.fecha!.month == m)
                    .fold(0.0, (a, e) => a + e.monto) +
                planillaMensual,
          ),
      ];
    }
    if (p.dias == 1) {
      return [
        for (var h = 6; h <= 22; h += 2)
          PuntoDia(
            '${h}h',
            cobrados
                .where((x) => x.creadoEn!.hour >= h && x.creadoEn!.hour < h + 2)
                .fold(0.0, (a, x) => a + x.costoTotal),
            gastos
                .where((e) => e.fecha!.hour >= h && e.fecha!.hour < h + 2)
                .fold(0.0, (a, e) => a + e.monto),
          ),
      ];
    }
    return [
      for (var i = 0; i < p.dias; i++)
        () {
          final d = DateTime(p.inicio.year, p.inicio.month, p.inicio.day + i);
          bool mismo(DateTime? x) =>
              x != null &&
              x.year == d.year &&
              x.month == d.month &&
              x.day == d.day;
          return PuntoDia(
            p.tipo == TipoPeriodo.mes ? '${d.day}' : '${d.day}/${d.month}',
            cobrados
                .where((x) => mismo(x.creadoEn))
                .fold(0.0, (a, x) => a + x.costoTotal),
            gastos
                    .where((e) => mismo(e.fecha))
                    .fold(0.0, (a, e) => a + e.monto) +
                planillaMensual / 30,
          );
        }(),
    ];
  }

  // — Salud del negocio (sección compacta) —
  double get cobertura =>
      egresos > 0 ? ingresos / egresos * 100 : (ingresos > 0 ? 100 : 0);

  double? get pesoPlanilla =>
      ingresos > 0 ? planillaPeriodo / ingresos * 100 : null;

  double? get clientesRecurrentes {
    final porCliente = <String, int>{};
    for (final p in cobrados) {
      porCliente[p.clienteId] = (porCliente[p.clienteId] ?? 0) + 1;
    }
    if (porCliente.isEmpty) return null;
    return porCliente.values.where((n) => n > 1).length /
        porCliente.length *
        100;
  }

  double? proyeccionMes(DateTime hoy) {
    if (periodo.tipo != TipoPeriodo.mes || hoy.day <= 2) return null;
    final diasMes = DateTime(hoy.year, hoy.month + 1, 0).day;
    return ingresos / hoy.day * diasMes;
  }
}
