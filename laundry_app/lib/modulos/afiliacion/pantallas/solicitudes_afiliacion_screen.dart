import 'package:flutter/material.dart';

import '../../../core/widgets/dashboard_widgets.dart';
import '../../../core/widgets/revision_solicitudes.dart';

/// El superadministrador revisa las solicitudes de afiliación: locales por
/// aprobar y postulaciones de repartidor.
class SolicitudesAfiliacionScreen extends StatelessWidget {
  const SolicitudesAfiliacionScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const DefaultTabController(
      length: 2,
      child: Scaffold(
        body: Column(
          children: [
            PanelHeader(
              rol: 'CEO',
              subtitulo: 'solicitudes de afiliación',
              icono: Icons.fact_check_outlined,
            ),
            PestanasPanel(
              tabs: [
                Tab(text: 'Locales por aprobar'),
                Tab(text: 'Repartidores por aprobar'),
              ],
            ),
            Expanded(
              child: TabBarView(
                children: [
                  ListaSolicitudesLavanderia(),
                  ListaSolicitudesRepartidor(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
