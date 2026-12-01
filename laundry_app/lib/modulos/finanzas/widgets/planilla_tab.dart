import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../datos/calculos_finanzas.dart';
import 'finanzas_widgets.dart';

/// Pestaña «Planilla» (RF-25): sueldo mensual de cada empleado activo y lo
/// que corresponde a los días del período elegido.
class PlanillaTab extends StatelessWidget {
  final DatosFinanzas datos;
  final VoidCallback onGestionarEquipo;
  const PlanillaTab({
    super.key,
    required this.datos,
    required this.onGestionarEquipo,
  });

  @override
  Widget build(BuildContext context) {
    final d = datos;
    final dias = d.periodo.dias;
    if (d.planilla.isEmpty || d.planillaMensual <= 0) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          BloqueFinanzas(
            titulo: 'Planilla',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  d.planilla.isEmpty
                      ? 'Todavía no tienes empleados en tu equipo.'
                      : 'Tus empleados aún no tienen salario definido, así que la planilla no se puede calcular.',
                  style: const TextStyle(color: Colors.black54),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: 48,
                  child: FilledButton.tonalIcon(
                    onPressed: onGestionarEquipo,
                    icon: const Icon(Icons.groups_outlined),
                    label: const Text('Gestionar equipo'),
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        BloqueFinanzas(
          titulo: 'Planilla del período',
          subtitulo:
              'Sueldos repartidos en $dias día${dias == 1 ? '' : 's'} (mes de 30 días)',
          child: Column(
            children: [
              for (var i = 0; i < d.planilla.length; i++) ...[
                if (i > 0) const Divider(height: 1, color: Color(0xFFEEF3F9)),
                _Fila(linea: d.planilla[i]),
              ],
              const Divider(height: 20),
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Total de la planilla',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                      ),
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        bs(d.planillaPeriodo),
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 17,
                          color: colEgreso,
                        ),
                      ),
                      Text(
                        '${bs(d.planillaMensual)} al mes',
                        style: const TextStyle(
                          color: Colors.black54,
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
        if (d.faltanSalarios)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Row(
              children: [
                Icon(
                  Icons.warning_amber_rounded,
                  color: Colors.orange.shade800,
                ),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'A algún empleado le falta el salario: la planilla está incompleta.',
                    style: TextStyle(fontSize: 13.5),
                  ),
                ),
                TextButton(
                  onPressed: onGestionarEquipo,
                  child: const Text('Gestionar equipo'),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _Fila extends StatelessWidget {
  final LineaPlanilla linea;
  const _Fila({required this.linea});

  @override
  Widget build(BuildContext context) {
    final e = linea.empleado;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: AppTheme.primary.withValues(alpha: 0.12),
            child: Text(
              e.nombre.isEmpty ? '?' : e.nombre[0].toUpperCase(),
              style: TextStyle(
                color: AppTheme.primary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  e.nombre,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 14.5,
                  ),
                ),
                Text(
                  linea.salarioMensual == null
                      ? 'Salario sin definir'
                      : 'Salario: ${bs(linea.salarioMensual!)} al mes',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: linea.salarioMensual == null
                        ? Colors.orange.shade800
                        : Colors.black54,
                  ),
                ),
              ],
            ),
          ),
          Text(
            bs(linea.delPeriodo),
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
          ),
        ],
      ),
    );
  }
}
