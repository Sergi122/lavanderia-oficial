import 'package:flutter/material.dart';

import '../../../core/widgets/ui_mock.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/contrato/datos/admin_empleados_repository.dart';
import '../../../core/sesion/auth_repository.dart';
import '../../../core/contrato/modelos/convocatoria.dart';
import '../datos/mis_postulaciones.dart';

/// Convocatorias abiertas de cualquier lavandería, visibles para cualquier
/// empleado sin importar si ya está trabajando o no (puede querer cambiar).
class ConvocatoriasEmpleadoScreen extends ConsumerStatefulWidget {
  const ConvocatoriasEmpleadoScreen({super.key});

  @override
  ConsumerState<ConvocatoriasEmpleadoScreen> createState() =>
      _ConvocatoriasEmpleadoScreenState();
}

/// Puestos típicos para filtrar rápido; se compara contra el texto del puesto.
const _filtros = ['Todas', 'Lavado', 'Planchado', 'Reparto', 'Atención'];

class _ConvocatoriasEmpleadoScreenState
    extends ConsumerState<ConvocatoriasEmpleadoScreen> {
  String _busqueda = '';
  String _filtro = 'Todas';

  bool _coincide(Convocatoria c) {
    final texto = '${c.puesto} ${c.lavanderiaNombre} ${c.descripcion}'
        .toLowerCase();
    final porFiltro =
        _filtro == 'Todas' ||
        texto.contains(_filtro.toLowerCase().substring(0, 5));
    return porFiltro && texto.contains(_busqueda.toLowerCase());
  }

  Future<void> _postular(
    BuildContext context,
    Convocatoria c,
    String uid,
    String nombre,
    String telefono,
  ) async {
    final repo = ref.read(adminEmpleadosRepositoryProvider);
    // dcu10 flujo alterno «Postulación repetida»: se revisa antes de abrir
    // el formulario, no recién al enviarlo.
    if (await repo.yaPostulo(c.id, uid)) {
      if (context.mounted) _avisarRepetida(context);
      return;
    }
    if (!context.mounted) return;
    final mensajeCtrl = TextEditingController();
    final confirmado = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Postular a ${c.puesto}'),
        content: TextField(
          controller: mensajeCtrl,
          maxLines: 3,
          decoration: const InputDecoration(
            labelText: 'Mensaje para el admin (opcional)',
            alignLabelWithHint: true,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Postular'),
          ),
        ],
      ),
    );
    if (confirmado != true) return;
    try {
      await repo.postular(c.id, uid, nombre, telefono, mensajeCtrl.text.trim());
    } on PostulacionRepetidaException {
      if (context.mounted) _avisarRepetida(context);
      return;
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se pudo enviar la postulación: $e')),
        );
      }
      return;
    }
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('¡Postulación enviada!')));
    }
  }

  void _avisarRepetida(BuildContext context) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Ya postulaste a esta convocatoria')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final appUser = ref.watch(currentAppUserProvider).valueOrNull;
    final convocatoriasAsync = ref.watch(convocatoriasAbiertasProvider);

    return Scaffold(
      appBar: const BarraMock(titulo: 'Convocatorias'),
      body: convocatoriasAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error: $e')),
        data: (convocatorias) {
          if (convocatorias.isEmpty) {
            return const Center(
              child: Text(
                'No hay convocatorias abiertas por ahora.',
                style: TextStyle(color: Colors.black54),
              ),
            );
          }
          final visibles = convocatorias.where(_coincide).toList();
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
            children: [
              BuscadorMock(
                pista: 'Buscar por zona o puesto',
                onChanged: (v) => setState(() => _busqueda = v.trim()),
              ),
              const SizedBox(height: 10),
              ChipsMock(
                opciones: _filtros,
                elegido: _filtros.indexOf(_filtro),
                onElegir: (i) => setState(() => _filtro = _filtros[i]),
              ),
              const SizedBox(height: 14),
              if (visibles.isEmpty)
                const Padding(
                  padding: EdgeInsets.only(top: 24),
                  child: Text(
                    'Ninguna convocatoria coincide con tu búsqueda.',
                    textAlign: TextAlign.center,
                    style: Mock.sub,
                  ),
                ),
              for (final c in visibles)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _TarjetaConvocatoria(
                    c: c,
                    onPostular: appUser == null
                        ? null
                        : () => _postular(
                            context,
                            c,
                            appUser.uid,
                            appUser.nombre,
                            appUser.telefono,
                          ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _TarjetaConvocatoria extends StatelessWidget {
  final Convocatoria c;
  final VoidCallback? onPostular;
  const _TarjetaConvocatoria({required this.c, this.onPostular});

  @override
  Widget build(BuildContext context) {
    Widget dato(IconData i, String t) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Mock.azulSuave,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(i, size: 15, color: Mock.azul),
          const SizedBox(width: 6),
          Text(
            t,
            style: const TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 12.5,
              color: Mock.tinta,
            ),
          ),
        ],
      ),
    );
    return TarjetaMock(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(c.puesto, style: Mock.fuerte.copyWith(fontSize: 17)),
                    Text(c.lavanderiaNombre, style: Mock.sub),
                  ],
                ),
              ),
              const PildoraEstado('Abierta', color: Mock.verde),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              dato(
                Icons.account_balance_wallet_outlined,
                'Bs ${c.salario.toStringAsFixed(0)}/mes',
              ),
              if (c.horario.isNotEmpty) dato(Icons.schedule_rounded, c.horario),
            ],
          ),
          if (c.descripcion.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              c.descripcion,
              style: const TextStyle(
                color: Mock.gris,
                fontSize: 13.5,
                height: 1.4,
              ),
            ),
          ],
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: _BotonPostular(convocatoriaId: c.id, onPostular: onPostular),
          ),
        ],
      ),
    );
  }
}

/// «Postular», o «Ya postulaste» deshabilitado si el empleado ya mandó su
/// postulación a esta convocatoria (dcu10 «Postulación repetida»).
class _BotonPostular extends ConsumerWidget {
  final String convocatoriaId;
  final VoidCallback? onPostular;

  const _BotonPostular({required this.convocatoriaId, this.onPostular});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final yaPostule = ref.watch(yaPostuleProvider(convocatoriaId));
    if (yaPostule.valueOrNull == true) {
      return const OutlinedButton(
        onPressed: null,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.check_circle_outline, size: 18),
            SizedBox(width: 6),
            Text('Ya postulaste'),
          ],
        ),
      );
    }
    return FilledButton.icon(
      // Mientras se confirma si ya postuló, el botón espera.
      onPressed: yaPostule.isLoading ? null : onPostular,
      icon: const Icon(Icons.send_outlined),
      label: const Text('Postular'),
      style: FilledButton.styleFrom(
        padding: const EdgeInsets.symmetric(vertical: 14),
      ),
    );
  }
}
