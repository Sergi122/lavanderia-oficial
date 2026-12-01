// Casos CP-1.7, CP-1.8, CP-3.4, CP-9.1, CP-9.2 y CP-10.1 a CP-10.3 del
// documento: roles/usuarios, horario y la IA de prendas.
//
// La IA (MobileNetV2/TFLite) NO se carga aquí: se simula su salida (lista de
// probabilidades) y se prueba la lógica que decide qué hacer con ella. Así la
// prueba es rápida, repetible y no depende del modelo ni del celular.
import 'package:flutter_test/flutter_test.dart';
import 'package:laundry_app/core/contrato/modelos/app_user.dart';
import 'package:laundry_app/core/contrato/modelos/horario_atencion.dart';
import 'package:laundry_app/core/contrato/modelos/lavanderia.dart';
import 'package:laundry_app/core/ia/clasificador_tipos.dart';

/// Mock del servicio de IA: devuelve siempre las probabilidades que le demos.
class _IaFalsa {
  _IaFalsa(this.probabilidades);
  final List<double> probabilidades;
  static const etiquetas = ['camisa', 'jeans', 'vestido', 'edredon'];
  List<PrediccionPrenda> clasificar() =>
      ordenarPredicciones(etiquetas, probabilidades);
}

/// Misma regla que usa registrar_prendas_screen.dart para aceptar la IA.
bool _iaSegura(List<PrediccionPrenda> p) =>
    p.isNotEmpty && p.first.confianza >= confianzaMinima;

void main() {
  group('Roles de usuario', () {
    test('CP-1.7 un rol desconocido o manipulado cae a "cliente" (el de menos permisos)',
        () {
      expect(userRoleFromString('dios'), UserRole.cliente);
      expect(userRoleFromString(''), UserRole.cliente);
      expect(userRoleFromString('verificador'), UserRole.cliente,
          reason: 'el rol verificador se eliminó el 11-nov');
    });
    test('CP-9.2 los 5 roles existentes se leen bien', () {
      for (final r in UserRole.values) {
        expect(userRoleFromString(r.name), r);
      }
      expect(UserRole.values, hasLength(5));
    });
    test('perfil sin "role" ni "activo": cliente activo', () {
      final u = AppUser.fromMap('u1', {'nombre': 'Ana', 'email': 'a@b.c'});
      expect(u.role, UserRole.cliente);
      expect(u.activo, isTrue);
    });
    test('CP-9.1 cuenta suspendida se lee como inactiva', () {
      final u = AppUser.fromMap('u1', {'role': 'admin', 'activo': false});
      expect(u.activo, isFalse);
    });
    test('CP-1.8 perfil del cliente completo solo con nombres, apellidos y ubicación',
        () {
      final incompleto = AppUser.fromMap('u1', {'nombres': 'Ana'});
      expect(incompleto.perfilCompleto, isFalse);
      final completo = AppUser.fromMap('u1', {
        'nombres': 'Ana',
        'apellidos': 'Prueba',
        'direccion': 'Av. Arce 123',
        'ubicacionLat': -16.5,
        'ubicacionLng': -68.1,
      });
      expect(completo.perfilCompleto, isTrue);
    });
  });

  group('Horario de atención', () {
    test('CP-3.4 días seguidos se comprimen: Lun-Vie, Dom', () {
      const h = HorarioAtencion(
          dias: [7, 1, 2, 3, 4, 5], horaApertura: '08:00', horaCierre: '20:00');
      expect(h.formatoLegible, 'Lun-Vie, Dom · 08:00-20:00');
    });
    test('horario incompleto no muestra nada', () {
      const h = HorarioAtencion(dias: [1], horaApertura: '', horaCierre: '18:00');
      expect(h.estaVacio, isTrue);
      expect(h.formatoLegible, '');
    });
  });

  group('IA de prendas (servicio simulado)', () {
    test('CP-10.1 confianza alta (0.92): se acepta y va a "Jeans"', () {
      final pred = _IaFalsa([0.03, 0.92, 0.04, 0.01]).clasificar();
      expect(pred.first.clase, 'jeans');
      expect(_iaSegura(pred), isTrue);
      expect(servicioParaClase(null, pred.first.clase), 'Jeans');
    });
    test('CP-10.2 límite: 0.75 se acepta, 0.74 pide confirmar a mano', () {
      expect(_iaSegura(_IaFalsa([0.75, 0.25, 0, 0]).clasificar()), isTrue);
      expect(_iaSegura(_IaFalsa([0.74, 0.26, 0, 0]).clasificar()), isFalse);
    });
    test('CP-10.3 la IA no devuelve nada (sin modelo / web sin soporte): pedir a mano',
        () {
      expect(_iaSegura(_IaFalsa([]).clasificar()), isFalse);
    });
    test('usa el nombre propio del servicio de la lavandería', () {
      final lav = Lavanderia.fromMap('L1', {
        'precios': {'Cobijas 2 plazas': 30},
        'iconosServicios': {'Cobijas 2 plazas': 'edredon'},
      });
      expect(servicioParaClase(lav, 'edredon'), 'Cobijas 2 plazas');
    });
    test('clase que el modelo no conoce: "Otras prendas"', () {
      expect(servicioParaClase(null, 'sombrero'), 'Otras prendas');
    });
  });
}
