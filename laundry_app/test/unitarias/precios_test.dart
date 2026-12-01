// Casos CP-3.1 a CP-3.3, CP-6.3 a CP-6.5 y CP-7.5 del documento: precios,
// descuentos y envío.
// Funciones puras: no tocan base de datos.
import 'package:flutter_test/flutter_test.dart';
import 'package:laundry_app/core/contrato/datos/precio_pedido.dart';
import 'package:laundry_app/core/contrato/modelos/lavanderia.dart';
import 'package:laundry_app/core/contrato/modelos/pedido.dart';

Lavanderia _lav({
  Map<String, double> precios = const {'Jeans': 10},
  double? porDocena,
  double? tope,
  double? kg,
  double envio = 8,
  double kmExtra = 0,
}) => Lavanderia.fromMap('L1', {
  'nombre': 'Prueba',
  'precios': precios,
  'descuentoPorDocena': porDocena,
  'descuentoMaximoPorcentaje': tope,
  'precioKg': kg,
  'costoEnvio': envio,
  'costoKmExtra': kmExtra,
});

void main() {
  group('CP-3.1 descuento por docena (valores límite)', () {
    final lav = _lav(porDocena: 5, tope: 15);

    test('0 y 11 piezas: sin descuento (no hay docena completa)', () {
      expect(lav.descuentoParaPiezas(0), 0);
      expect(lav.descuentoParaPiezas(11), 0);
    });
    test('12 piezas: primera docena = 5 %', () {
      expect(lav.descuentoParaPiezas(12), 5);
    });
    test('23 y 24 piezas: 5 % y 10 %', () {
      expect(lav.descuentoParaPiezas(23), 5);
      expect(lav.descuentoParaPiezas(24), 10);
    });
    test('CP-3.2 nunca pasa el tope (15 %) aunque haya 10 docenas', () {
      expect(lav.descuentoParaPiezas(36), 15);
      expect(lav.descuentoParaPiezas(120), 15);
    });
    test('lavandería sin descuento configurado: siempre 0', () {
      expect(_lav().descuentoParaPiezas(120), 0);
      expect(_lav(porDocena: 0).descuentoParaPiezas(120), 0);
    });
  });

  group('Costo de prendas', () {
    test('CP-6.5 pedido vacío o con cantidades 0/negativas cuesta 0', () {
      final lav = _lav();
      expect(costoPrendasPara(lav, {}, ModoCobroRegular.pieza, 0), 0);
      expect(
        costoPrendasPara(lav, {'Jeans': 0, 'Vestidos': -3},
            ModoCobroRegular.pieza, 0),
        0,
      );
    });

    test('CP-6.3 12 jeans a Bs 10 con 5 %/docena = Bs 114', () {
      expect(
        costoPrendasPara(_lav(porDocena: 5, tope: 20), {'Jeans': 12},
            ModoCobroRegular.pieza, 0),
        closeTo(114, 0.001),
      );
    });

    test('las prendas especiales (edredón) no reciben descuento por docena', () {
      final lav = _lav(
        precios: {'Edredones / cobijas': 30},
        porDocena: 10,
        tope: 30,
      );
      expect(
        costoPrendasPara(lav, {'Edredones / cobijas': 12},
            ModoCobroRegular.pieza, 0),
        360,
      );
    });

    test('por kilo sin precio por kilo configurado: la ropa regular cuesta 0',
        () {
      // Documenta el comportamiento actual (ver riesgo R-04 en arquitectura).
      expect(
        costoPrendasPara(_lav(), {'Jeans': 5}, ModoCobroRegular.kilo, 4),
        0,
      );
    });
  });

  group('CP-7.5 costo de envío por distancia', () {
    final lav = _lav(envio: 8, kmExtra: 2);
    test('hasta 3 km incluidos: tarifa base', () {
      expect(lav.costoEnvioPara(0), 8);
      expect(lav.costoEnvioPara(3), 8);
    });
    test('5 km: base + 2 km extra x Bs 2 = Bs 12', () {
      expect(lav.costoEnvioPara(5), 12);
    });
    test('se redondea a bolivianos enteros', () {
      expect(lav.costoEnvioPara(3.3), 9); // 8 + 0.6 = 8.6 → 9
    });
    test('tarifa fija cuando costoKmExtra = 0', () {
      expect(_lav(envio: 8).costoEnvioPara(25), 8);
    });
  });

  group('Bugs corregidos el 18-nov (regresión)', () {
    test(
      'CP-3.3 BUG-01 sin tope, el descuento no pasa de 100 % ni el precio de Bs 0',
      () {
        final lav = _lav(porDocena: 10); // el admin deja vacío el tope
        final costo = costoPrendasPara(
            lav, {'Jeans': 132}, ModoCobroRegular.pieza, 0);
        expect(lav.descuentoParaPiezas(132), 100);
        expect(costo, 0);
        // Tope mal escrito (150 %) también queda en 100 %.
        expect(_lav(porDocena: 10, tope: 150).descuentoParaPiezas(240), 100);
      },
    );

    test(
      'CP-6.4 BUG-02 modo "docena" (ya no se usa) se cobra por pieza',
      () {
        final costo = costoPrendasPara(
            _lav(), {'Jeans': 24}, ModoCobroRegular.docena, 2);
        // Ahora se cobra por pieza: 24 jeans a Bs 10.
        expect(costo, 240);
      },
    );
  });
}
