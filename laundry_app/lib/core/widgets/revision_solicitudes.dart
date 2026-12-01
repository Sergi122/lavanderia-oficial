import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../contrato/datos/afiliacion_repository.dart';
import '../contrato/modelos/solicitud_lavanderia.dart';
import '../contrato/modelos/solicitud_repartidor.dart';
import '../theme/app_theme.dart';
import 'solicitud_widgets.dart';

// Revisión de solicitudes de afiliación por el superadministrador, en una
// sola etapa: locales por aprobar (identidad del dueño + local) y
// postulaciones de repartidor (carnet, selfies, matrícula y licencia).

/// Lista de solicitudes para abrir una lavandería, con aprobar y rechazar.
class ListaSolicitudesLavanderia extends ConsumerWidget {
  const ListaSolicitudesLavanderia();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final solicitudesAsync = ref.watch(solicitudesLavanderiaPendientesProvider);

    return solicitudesAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('Error al cargar solicitudes: $e')),
      data: (solicitudes) {
        if (solicitudes.isEmpty) {
          return const Center(
            child: Text(
              'No hay locales esperando revisión.',
              style: TextStyle(color: Colors.black54),
            ),
          );
        }
        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            for (final s in solicitudes)
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: _SolicitudLavanderiaCard(solicitud: s),
              ),
          ],
        );
      },
    );
  }
}

/// Lista de postulaciones para repartir, con aprobar y rechazar.
class ListaSolicitudesRepartidor extends ConsumerWidget {
  const ListaSolicitudesRepartidor();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final solicitudesAsync = ref.watch(solicitudesRepartidorPendientesProvider);

    return solicitudesAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('Error al cargar solicitudes: $e')),
      data: (solicitudes) {
        if (solicitudes.isEmpty) {
          return const Center(
            child: Text(
              'No hay postulaciones de repartidor pendientes.',
              style: TextStyle(color: Colors.black54),
            ),
          );
        }
        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            for (final s in solicitudes)
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: _SolicitudRepartidorCard(solicitud: s),
              ),
          ],
        );
      },
    );
  }
}

class _SolicitudLavanderiaCard extends ConsumerWidget {
  final SolicitudLavanderia solicitud;
  const _SolicitudLavanderiaCard({required this.solicitud});

  Future<void> _abrirEnMaps() async {
    final uri = Uri.parse(
      'https://www.google.com/maps/search/?api=1&query=${solicitud.lat},${solicitud.lng}',
    );
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              solicitud.nombre,
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17),
            ),
            const SizedBox(height: 4),
            Text(
              solicitud.nit.isEmpty
                  ? 'NIT: no registrado'
                  : 'NIT: ${solicitud.nit}',
              style: const TextStyle(color: Colors.black54),
            ),
            const SizedBox(height: 4),
            Text(
              solicitud.direccion,
              style: const TextStyle(color: Colors.black54),
            ),
            if (solicitud.nombrePropietario.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                'Propietario: ${solicitud.nombrePropietario}'
                '${solicitud.ciPropietario.isEmpty ? '' : ' · CI ${solicitud.ciPropietario}'}'
                '${solicitud.telefonoPropietario.isEmpty ? '' : ' · ${solicitud.telefonoPropietario}'}',
                style: const TextStyle(color: Colors.black54, fontSize: 12),
              ),
            ],
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final serv in solicitud.servicios)
                  Chip(
                    label: Text(serv),
                    backgroundColor: const Color(0xFFEFF6F6),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: _abrirEnMaps,
              icon: const Icon(Icons.map_outlined),
              label: const Text('Ver ubicación en Google Maps'),
            ),
            const SizedBox(height: 14),
            const Text(
              'Carnet del propietario',
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
            ),
            const SizedBox(height: 6),
            FotosCarnet(
              anversoBase64: solicitud.carnetAnversoBase64,
              reversoBase64: solicitud.carnetReversoBase64,
            ),
            const SizedBox(height: 14),
            const Text(
              'Selfies de verificación (compara con el carnet)',
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
            ),
            const SizedBox(height: 6),
            FotosSelfies(
              frenteBase64: solicitud.selfieFrenteBase64,
              izquierdaBase64: solicitud.selfieIzquierdaBase64,
              derechaBase64: solicitud.selfieDerechaBase64,
            ),
            const SizedBox(height: 10),
            BadgeVerificacionAutomatica(
              distancia: solicitud.verificacionAutomaticaDistancia,
              coincide: solicitud.verificacionAutomaticaCoincide,
            ),
            BadgeDuplicado(
              posibleDuplicado: solicitud.posibleDuplicado,
              motivo: solicitud.motivoDuplicado,
            ),
            BadgeDuplicado(
              posibleDuplicado: solicitud.pruebaVidaOk == false,
              motivo: 'Prueba de vida: ${solicitud.motivoPruebaVida}',
            ),
            if (solicitud.fotosBase64.isNotEmpty) ...[
              const SizedBox(height: 14),
              const Text(
                'Fotos del local',
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
              ),
              const SizedBox(height: 6),
              SizedBox(
                height: 90,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: solicitud.fotosBase64.length,
                  separatorBuilder: (context, index) =>
                      const SizedBox(width: 8),
                  itemBuilder: (context, index) => ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.memory(
                      base64Decode(solicitud.fotosBase64[index]),
                      width: 90,
                      height: 90,
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 10),
            const Text(
              'Revisa la identidad del dueño (carnet y selfies) y el local '
              '(ubicación, NIT y fotos). Al aprobar, la lavandería se publica '
              'en el mapa y el dueño pasa a ser su administrador.',
              style: TextStyle(
                color: Colors.black45,
                fontSize: 12,
                fontStyle: FontStyle.italic,
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () async {
                      final motivo = await pedirMotivoRechazo(context);
                      if (motivo == null) return;
                      await ref
                          .read(afiliacionRepositoryProvider)
                          .rechazarLavanderia(solicitud.propietarioUid, motivo);
                    },
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.red,
                    ),
                    child: const Text('Rechazar'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    onPressed: () => ref
                        .read(afiliacionRepositoryProvider)
                        .aprobarLavanderia(solicitud),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.primary,
                      foregroundColor: Colors.white,
                    ),
                    child: const Text('Aprobar local'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SolicitudRepartidorCard extends ConsumerWidget {
  final SolicitudRepartidor solicitud;
  const _SolicitudRepartidorCard({required this.solicitud});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              solicitud.nombre,
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17),
            ),
            const SizedBox(height: 4),
            Text(
              'CI: ${solicitud.ci} · Cel: ${solicitud.telefono}',
              style: const TextStyle(color: Colors.black54),
            ),
            const SizedBox(height: 4),
            Text(
              'Placa de la moto: ${solicitud.placaMoto}',
              style: const TextStyle(color: Colors.black54),
            ),
            const SizedBox(height: 14),
            const Text(
              'Carnet del repartidor',
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
            ),
            const SizedBox(height: 6),
            FotosCarnet(
              anversoBase64: solicitud.carnetAnversoBase64,
              reversoBase64: solicitud.carnetReversoBase64,
            ),
            const SizedBox(height: 14),
            const Text(
              'Selfies de verificación (compara con el carnet)',
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
            ),
            const SizedBox(height: 6),
            FotosSelfies(
              frenteBase64: solicitud.selfieFrenteBase64,
              izquierdaBase64: solicitud.selfieIzquierdaBase64,
              derechaBase64: solicitud.selfieDerechaBase64,
            ),
            const SizedBox(height: 10),
            BadgeVerificacionAutomatica(
              distancia: solicitud.verificacionAutomaticaDistancia,
              coincide: solicitud.verificacionAutomaticaCoincide,
            ),
            BadgeDuplicado(
              posibleDuplicado: solicitud.posibleDuplicado,
              motivo: solicitud.motivoDuplicado,
            ),
            BadgeDuplicado(
              posibleDuplicado: solicitud.pruebaVidaOk == false,
              motivo: 'Prueba de vida: ${solicitud.motivoPruebaVida}',
            ),
            BadgeDiscrepanciaDocumentos(
              discrepancia: solicitud.discrepanciaDocumentos,
              motivo: solicitud.motivoDiscrepancia,
            ),
            if (solicitud.matriculaMotoBase64.isNotEmpty) ...[
              const SizedBox(height: 14),
              const Text(
                'Matrícula de la moto',
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.memory(
                  base64Decode(solicitud.matriculaMotoBase64),
                  height: 160,
                  width: double.infinity,
                  fit: BoxFit.cover,
                ),
              ),
            ],
            if (solicitud.licenciaConducirBase64.isNotEmpty) ...[
              const SizedBox(height: 14),
              const Text(
                'Licencia de conducir de motos',
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.memory(
                  base64Decode(solicitud.licenciaConducirBase64),
                  height: 160,
                  width: double.infinity,
                  fit: BoxFit.cover,
                ),
              ),
            ],
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () async {
                      final motivo = await pedirMotivoRechazo(context);
                      if (motivo == null) return;
                      await ref
                          .read(afiliacionRepositoryProvider)
                          .rechazarRepartidor(solicitud.uid, motivo);
                    },
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.red,
                    ),
                    child: const Text('Rechazar'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    onPressed: () => ref
                        .read(afiliacionRepositoryProvider)
                        .aprobarRepartidor(solicitud),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.primary,
                      foregroundColor: Colors.white,
                    ),
                    child: const Text('Aprobar'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
