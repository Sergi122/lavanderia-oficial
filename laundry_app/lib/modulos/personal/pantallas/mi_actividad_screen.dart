import 'package:flutter/material.dart';

import '../../../core/widgets/ui_mock.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/contrato/modelos/actividades.dart';
import '../../../core/sesion/auth_repository.dart';
import '../../../core/contrato/datos/actividad_auto.dart';
import '../../../core/contrato/datos/lavanderia_repository.dart';
import '../../../core/contrato/modelos/lavanderia.dart';

/// WF-15 · Mi actividad (RF-26): la actividad sale sola de los pedidos (al
/// aceptar uno trabaja; sin pedidos en proceso descansa). Aquí el empleado solo
/// elige en qué etapa del trabajo se le ve. El dueño la ve en la ciudad 3D.
class MiActividadScreen extends ConsumerWidget {
  const MiActividadScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final u = ref.watch(currentAppUserProvider).valueOrNull;
    // solo descanso y las máquinas que tiene SU lavandería
    final maquinas =
        ref
            .watch(lavanderiaPorIdProvider(u?.lavanderiaId ?? ''))
            .valueOrNull
            ?.maquinas ??
        Lavanderia.maquinasPorDefecto;
    final opciones = ['descanso', ...etapasDeTrabajo(maquinas)];
    return Scaffold(
      appBar: const BarraMock(titulo: 'Mi actividad'),
      body: u == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
              children: [
                const Text(
                  '¿Qué estás haciendo ahora?',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 17),
                ),
                const SizedBox(height: 6),
                Text(
                  'No tienes que marcar nada: al aceptar un pedido se te ve '
                  'trabajando y, si no tienes pedidos en proceso, descansando. '
                  'Recibir y entregar ropa en el mostrador se anima solo.'
                  '${u.actividadEn == null ? '' : ' Último cambio: ${DateFormat('HH:mm').format(u.actividadEn!)}.'}',
                  style: const TextStyle(color: Colors.black54),
                ),
                const SizedBox(height: 10),
                RadioGroup<String>(
                  groupValue: u.actividad,
                  onChanged: (v) {
                    if (v != null)
                      ref
                          .read(authRepositoryProvider)
                          .cambiarActividad(u.uid, v);
                  },
                  child: Column(
                    children: [
                      for (final e in actividades.entries.where(
                        (e) => opciones.contains(e.key),
                      ))
                        RadioListTile<String>(
                          value: e.key,
                          secondary: Icon(e.value.$1, color: AppTheme.primary),
                          title: Text(e.value.$2),
                        ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}
