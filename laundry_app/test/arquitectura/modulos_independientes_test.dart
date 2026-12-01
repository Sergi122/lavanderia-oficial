// Regla de la división por módulos (documento, 3.2.2.3): cada módulo de
// lib/modulos/ solo puede importar su propia carpeta y el núcleo común
// (lib/core/). Si un módulo necesita una pantalla de otro, la abre por su
// ruta (lib/core/routing/rutas_modulos.dart) sin importar su código.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  test('ningún módulo importa código de otro módulo', () {
    final raiz = Directory('lib/modulos');
    final errores = <String>[];
    final rx = RegExp(r"^(?:import|export)\s+'([^']+)'", multiLine: true);
    for (final f in raiz.listSync(recursive: true).whereType<File>()) {
      if (!f.path.endsWith('.dart')) continue;
      final rel = p.relative(f.path, from: raiz.path);
      final modulo = p.split(rel).first;
      for (final m in rx.allMatches(f.readAsStringSync())) {
        final imp = m.group(1)!;
        String? destino;
        if (imp.startsWith('package:laundry_app/')) {
          destino = imp.substring('package:laundry_app/'.length);
        } else if (!imp.startsWith('package:') && !imp.startsWith('dart:')) {
          destino = p.relative(
            p.normalize(p.join(p.dirname(f.path), imp)),
            from: 'lib',
          );
        }
        if (destino == null || !destino.startsWith('modulos/')) continue;
        final otro = p.split(destino)[1];
        if (otro != modulo) errores.add('$rel -> $destino');
      }
    }
    expect(errores, isEmpty, reason: errores.join('\n'));
  });

  test('los diez módulos existen', () {
    final esperados = {
      'cuentas',
      'localizacion',
      'lavanderia',
      'personal',
      'finanzas',
      'pedidos_cliente',
      'reparto',
      'afiliacion',
      'plataforma',
      'procesamiento',
    };
    final hay = Directory('lib/modulos')
        .listSync()
        .whereType<Directory>()
        .map((d) => p.basename(d.path))
        .toSet();
    expect(hay, esperados);
  });

  test('el núcleo (lib/core) no importa ningún módulo', () {
    final errores = <String>[];
    final rx = RegExp(r"^(?:import|export)\s+'([^']+)'", multiLine: true);
    for (final f in Directory(
      'lib/core',
    ).listSync(recursive: true).whereType<File>()) {
      if (!f.path.endsWith('.dart')) continue;
      for (final m in rx.allMatches(f.readAsStringSync())) {
        final imp = m.group(1)!;
        if (imp.contains('modulos/')) errores.add('${f.path} -> $imp');
      }
    }
    expect(errores, isEmpty, reason: errores.join('\n'));
  });

  test('cada módulo tiene su main_<modulo>.dart que solo carga ese módulo', () {
    final rx = RegExp(r"^import\s+'modulos/([^/]+)/", multiLine: true);
    for (final d in Directory(
      'lib/modulos',
    ).listSync().whereType<Directory>()) {
      final m = p.basename(d.path);
      final main = File('lib/main_$m.dart');
      expect(main.existsSync(), isTrue, reason: 'falta lib/main_$m.dart');
      expect(
        File('lib/modulos/$m/modulo_$m.dart').existsSync(),
        isTrue,
        reason: 'falta lib/modulos/$m/modulo_$m.dart',
      );
      final cargados = rx
          .allMatches(main.readAsStringSync())
          .map((x) => x.group(1))
          .toSet();
      expect(cargados, {m}, reason: 'main_$m.dart carga $cargados');
    }
  });
}
