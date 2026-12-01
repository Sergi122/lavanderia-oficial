/// Hoja con el perfil del empleado (foto, edad, contacto, bio y CV). La usan Personal y el panel 3D.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:printing/printing.dart';
import 'package:url_launcher/url_launcher.dart';

import '../contrato/modelos/app_user.dart';
import '../escena_3d/ciudad_3d.dart';
import '../theme/app_theme.dart';

class DatoPerfil extends StatelessWidget {
  final IconData icono;
  final String texto;
  final bool destacado;
  const DatoPerfil({
    required this.icono,
    required this.texto,
    this.destacado = false,
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Row(
      children: [
        Icon(icono, size: 17, color: AppTheme.primary),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            texto,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: destacado ? FontWeight.w800 : FontWeight.w500,
              color: destacado ? AppTheme.tinta : Colors.black87,
            ),
          ),
        ),
      ],
    ),
  );
}

/// Abre (o descarga, en web) el CV que el empleado subió al postular o en su perfil.
Future<void> abrirCv(String nombre, String cvBase64) => Printing.sharePdf(
  bytes: base64Decode(cvBase64),
  filename: nombre.isEmpty ? 'cv.pdf' : nombre,
);

/// Perfil completo del empleado para el admin: foto, edad, contacto, bio y CV.
/// [edadDeclarada] y [ci] vienen de la postulación, por si el empleado aún no
/// cargó su fecha de nacimiento en el perfil.
Future<void> verPerfilEmpleado(
  BuildContext context,
  AppUser e, {
  int? edadDeclarada,
  String ci = '',
}) {
  final foto = e.fotoBase64;
  final f = e.fechaNacimiento;
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    // SobreCiudad3D: en el panel 3D el iframe de la ciudad no se come los clics.
    builder: (context) => SobreCiudad3D(
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: Column(
            children: [
              CircleAvatar(
                radius: 48,
                backgroundColor: AppTheme.primary.withValues(alpha: 0.12),
                backgroundImage: foto.isEmpty
                    ? null
                    : MemoryImage(base64Decode(foto)),
                child: foto.isEmpty
                    ? Text(
                        e.nombre.trim().isEmpty
                            ? '?'
                            : e.nombre.trim()[0].toUpperCase(),
                        style: TextStyle(
                          fontSize: 36,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.primary,
                        ),
                      )
                    : null,
              ),
              const SizedBox(height: 12),
              Text(
                e.nombre,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                e.lavanderiaId == null ? 'Buscando trabajo' : 'Empleado activo',
                style: const TextStyle(color: Colors.black54),
              ),
              const SizedBox(height: 18),
              if (e.edad != null)
                DatoPerfil(
                  icono: Icons.cake_outlined,
                  texto:
                      '${e.edad} años (${f!.day.toString().padLeft(2, '0')}/${f.month.toString().padLeft(2, '0')}/${f.year})',
                ),
              if (e.edad == null && edadDeclarada != null && edadDeclarada > 0)
                DatoPerfil(
                  icono: Icons.cake_outlined,
                  texto: '$edadDeclarada años',
                ),
              if (ci.isNotEmpty)
                DatoPerfil(icono: Icons.badge_outlined, texto: 'CI $ci'),
              if (e.telefono.isNotEmpty)
                DatoPerfil(icono: Icons.phone_outlined, texto: e.telefono),
              if (e.email.isNotEmpty)
                DatoPerfil(icono: Icons.mail_outline, texto: e.email),
              if (e.direccion.isNotEmpty)
                DatoPerfil(icono: Icons.home_outlined, texto: e.direccion),
              if (e.salarioEmpleado != null)
                DatoPerfil(
                  icono: Icons.payments_outlined,
                  texto: 'Bs ${e.salarioEmpleado!.toStringAsFixed(0)} al mes',
                  destacado: true,
                ),
              if (e.bioEmpleado.isNotEmpty) ...[
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Sobre mí',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
                const SizedBox(height: 4),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(e.bioEmpleado),
                ),
              ],
              const SizedBox(height: 18),
              Row(
                children: [
                  if (e.cvBase64.isNotEmpty)
                    Expanded(
                      child: FilledButton.tonalIcon(
                        onPressed: () => abrirCv(e.cvNombre, e.cvBase64),
                        icon: const Icon(Icons.description_outlined, size: 18),
                        label: const Text('Ver CV'),
                      ),
                    ),
                  if (e.cvBase64.isNotEmpty && e.telefono.isNotEmpty)
                    const SizedBox(width: 10),
                  if (e.telefono.isNotEmpty)
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () =>
                            launchUrl(Uri.parse('tel:${e.telefono}')),
                        icon: const Icon(Icons.call, size: 18),
                        label: const Text('Llamar'),
                      ),
                    ),
                ],
              ),
              if (e.cvBase64.isEmpty)
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: Text(
                    'Todavía no subió su CV.',
                    style: TextStyle(color: Colors.black54),
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}
