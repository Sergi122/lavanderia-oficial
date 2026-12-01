import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/contrato/datos/admin_empleados_repository.dart';
import '../../../core/contrato/datos/lavanderia_repository.dart';
import '../../../core/contrato/datos/pedido_repository.dart';
import '../../../core/marcos/marco_web.dart';
import '../../../core/routing/rutas_modulos.dart';
import '../../../core/sesion/auth_repository.dart';
import '../../../core/theme/app_theme.dart';
import '../datos/calculos_finanzas.dart';
import '../datos/finanzas_repository.dart';
import '../widgets/dialogo_registrar_egreso.dart';
import '../widgets/gastos_tab.dart';
import '../widgets/informe_tab.dart';
import '../widgets/planilla_tab.dart';
import '../widgets/resumen_tab.dart';
import '../widgets/selector_periodo.dart';

/// S5 · Control de finanzas (solo el dueño). Menú arriba con 4 pestañas
/// según los casos de uso y un selector de período que vale para todas:
///   Resumen  (RF-26, RF-23, RF-25) · Gastos (RF-24, RF-26.2)
///   Planilla (RF-25)               · Informe (RF-27)
class FinanzasScreen extends ConsumerStatefulWidget {
  const FinanzasScreen({super.key});

  @override
  ConsumerState<FinanzasScreen> createState() => _FinanzasScreenState();
}

class _FinanzasScreenState extends ConsumerState<FinanzasScreen> {
  Periodo _periodo = Periodo.de(TipoPeriodo.mes);

  void _cambiarPeriodo(TipoPeriodo tipo, DateTimeRange? rango) =>
      setState(() => _periodo = Periodo.de(tipo, elegido: rango));

  Future<void> _agregarGasto(String lavanderiaId) async {
    final nuevo = await mostrarDialogoRegistrarEgreso(context);
    if (nuevo == null) return;
    try {
      // El stream de egresos actualiza balance, gráfico y movimientos solo.
      await ref
          .read(finanzasRepositoryProvider)
          .agregarEgreso(
            lavanderiaId,
            nuevo.descripcion,
            nuevo.monto,
            fecha: nuevo.fecha,
            facturaBase64: nuevo.facturaBase64,
          );
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Egreso guardado')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se pudo guardar el egreso: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final lavanderiaId = ref
        .watch(currentAppUserProvider)
        .valueOrNull
        ?.lavanderiaId;

    return DefaultTabController(
      length: 4,
      child: MarcoAdmin(
        ruta: '/admin/finanzas',
        titulo: 'Finanzas',
        subtitulo: 'Ingresos, egresos y balance de tu lavandería',
        acciones: [
          if (lavanderiaId != null)
            FilledButton.icon(
              style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
              onPressed: () => _agregarGasto(lavanderiaId),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Agregar gasto'),
            ),
        ],
        child: lavanderiaId == null
            ? const Center(child: Text('No tienes una lavandería asignada.'))
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const _MenuFinanzas(),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
                    child: SelectorPeriodo(
                      periodo: _periodo,
                      onCambio: _cambiarPeriodo,
                    ),
                  ),
                  Expanded(
                    child: _Contenido(
                      lavanderiaId: lavanderiaId,
                      periodo: _periodo,
                      onAgregar: () => _agregarGasto(lavanderiaId),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

/// Menú secundario fijo; se desplaza de lado si no cabe (celular).
class _MenuFinanzas extends StatelessWidget {
  const _MenuFinanzas();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Color(0xFFE3E8F2))),
      ),
      child: TabBar(
        isScrollable: true,
        tabAlignment: TabAlignment.start,
        labelColor: AppTheme.primary,
        unselectedLabelColor: Colors.black54,
        indicatorColor: AppTheme.primary,
        indicatorWeight: 3,
        labelStyle: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
        unselectedLabelStyle: TextStyle(
          fontWeight: FontWeight.w500,
          fontSize: 15,
        ),
        tabs: [
          Tab(
            icon: Icon(Icons.dashboard_outlined, size: 20),
            text: 'Resumen',
            iconMargin: EdgeInsets.only(bottom: 2),
          ),
          Tab(
            icon: Icon(Icons.receipt_long_outlined, size: 20),
            text: 'Gastos',
            iconMargin: EdgeInsets.only(bottom: 2),
          ),
          Tab(
            icon: Icon(Icons.groups_outlined, size: 20),
            text: 'Planilla',
            iconMargin: EdgeInsets.only(bottom: 2),
          ),
          Tab(
            icon: Icon(Icons.picture_as_pdf_outlined, size: 20),
            text: 'Informe',
            iconMargin: EdgeInsets.only(bottom: 2),
          ),
        ],
      ),
    );
  }
}

class _Contenido extends ConsumerWidget {
  final String lavanderiaId;
  final Periodo periodo;
  final VoidCallback onAgregar;
  const _Contenido({
    required this.lavanderiaId,
    required this.periodo,
    required this.onAgregar,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lavanderiaAsync = ref.watch(lavanderiaPorIdProvider(lavanderiaId));
    final pedidosAsync = ref.watch(pedidosLavanderiaProvider(lavanderiaId));
    final egresosAsync = ref.watch(egresosProvider(lavanderiaId));
    final equipoAsync = ref.watch(equipoActualProvider(lavanderiaId));
    final todos = [lavanderiaAsync, pedidosAsync, egresosAsync, equipoAsync];

    final error = todos.map((a) => a.error).whereType<Object>().firstOrNull;
    if (error != null && todos.any((a) => !a.hasValue)) {
      return _Error(
        onReintentar: () {
          ref.invalidate(lavanderiaPorIdProvider(lavanderiaId));
          ref.invalidate(pedidosLavanderiaProvider(lavanderiaId));
          ref.invalidate(egresosProvider(lavanderiaId));
          ref.invalidate(equipoActualProvider(lavanderiaId));
        },
      );
    }
    if (todos.any((a) => !a.hasValue)) return const _Esqueleto();

    final lavanderia = lavanderiaAsync.value;
    if (lavanderia == null) {
      return const Center(child: Text('No se encontró tu lavandería.'));
    }
    final datos = DatosFinanzas.calcular(
      periodo: periodo,
      pedidos: pedidosAsync.value!,
      egresos: egresosAsync.value!,
      equipo: equipoAsync.value!,
    );
    return TabBarView(
      children: [
        ResumenTab(datos: datos),
        GastosTab(datos: datos, onAgregar: onAgregar),
        PlanillaTab(
          datos: datos,
          onGestionarEquipo: () => abrirGestionarEquipo(context),
        ),
        InformeTab(datos: datos, lavanderia: lavanderia),
      ],
    );
  }
}

class _Error extends StatelessWidget {
  final VoidCallback onReintentar;
  const _Error({required this.onReintentar});

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.cloud_off_outlined, size: 40, color: Colors.black45),
          const SizedBox(height: 10),
          const Text(
            'No pudimos cargar tus finanzas.',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          ),
          const Text(
            'Revisa tu conexión e inténtalo otra vez.',
            style: TextStyle(color: Colors.black54),
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 48,
            child: FilledButton.icon(
              onPressed: onReintentar,
              icon: const Icon(Icons.refresh),
              label: const Text('Reintentar'),
            ),
          ),
        ],
      ),
    ),
  );
}

/// Esqueleto gris mientras cargan los datos.
class _Esqueleto extends StatelessWidget {
  const _Esqueleto();

  @override
  Widget build(BuildContext context) {
    Widget caja(double alto) => Container(
      height: alto,
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: const Color(0xFFE9EEF5),
        borderRadius: BorderRadius.circular(20),
      ),
    );
    return Semantics(
      label: 'Cargando finanzas',
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        physics: const NeverScrollableScrollPhysics(),
        children: [caja(170), caja(60), caja(60), caja(240)],
      ),
    );
  }
}
