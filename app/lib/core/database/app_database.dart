import 'package:drift/drift.dart';

part 'app_database.g.dart';

class LocalPerfiles extends Table {
  IntColumn get id => integer()();
  IntColumn get rolId => integer()();
  TextColumn get rol => text()();
  TextColumn get nombreCompleto => text()();
  TextColumn get correo => text().withDefault(const Constant(''))();
  BoolColumn get activo => boolean().withDefault(const Constant(true))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class LocalMaterias extends Table {
  IntColumn get id => integer()();
  IntColumn get docenteId => integer()();
  TextColumn get docenteNombre => text().nullable()();
  TextColumn get nombre => text()();
  TextColumn get descripcion => text().withDefault(const Constant(''))();
  TextColumn get codigoAcceso => text().withDefault(const Constant(''))();
  TextColumn get periodoAcademico => text().withDefault(const Constant(''))();
  TextColumn get icono => text().withDefault(const Constant('menu_book'))();
  TextColumn get color => text().withDefault(const Constant('#5A5BD6'))();
  BoolColumn get activa => boolean().withDefault(const Constant(true))();
  IntColumn get versionContenido => integer().withDefault(const Constant(1))();
  IntColumn get estudiantesInscritos =>
      integer().withDefault(const Constant(0))();
  RealColumn get dominioPromedio => real().withDefault(const Constant(0))();
  IntColumn get estudiantesActivosHoy =>
      integer().withDefault(const Constant(0))();
  IntColumn get totalIntentos => integer().withDefault(const Constant(0))();
  RealColumn get porcentajeAcierto => real().withDefault(const Constant(0))();
  TextColumn get sincronizadoEn => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class LocalModulos extends Table {
  IntColumn get id => integer()();
  IntColumn get materiaId => integer()();
  TextColumn get titulo => text()();
  TextColumn get descripcion => text().withDefault(const Constant(''))();
  IntColumn get orden => integer()();
  TextColumn get icono => text().withDefault(const Constant('layers'))();
  BoolColumn get activo => boolean().withDefault(const Constant(true))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class LocalLecciones extends Table {
  IntColumn get id => integer()();
  IntColumn get moduloId => integer()();
  TextColumn get titulo => text()();
  TextColumn get resumenTeorico => text().nullable()();
  IntColumn get orden => integer()();
  IntColumn get xpRecompensa => integer().withDefault(const Constant(20))();
  BoolColumn get activo => boolean().withDefault(const Constant(true))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class LocalEjercicios extends Table {
  IntColumn get id => integer()();
  IntColumn get leccionId => integer()();
  TextColumn get tipoEjercicio => text()();
  IntColumn get nivelDificultad => integer()();
  TextColumn get enunciado => text()();
  TextColumn get fragmentoCodigo => text().nullable()();
  IntColumn get tiempoEstimadoSeg => integer().withDefault(const Constant(30))();
  TextColumn get explicacionPedagogica => text()();
  BoolColumn get activo => boolean().withDefault(const Constant(true))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class LocalOpciones extends Table {
  IntColumn get id => integer()();
  IntColumn get ejercicioId => integer()();
  TextColumn get textoOpcion => text()();
  BoolColumn get esCorrecta => boolean().withDefault(const Constant(false))();
  IntColumn get ordenCorrecto => integer().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class LocalInsignias extends Table {
  IntColumn get id => integer()();
  TextColumn get codigo => text()();
  TextColumn get nombre => text()();
  TextColumn get descripcion => text()();
  TextColumn get icono => text().withDefault(const Constant('military_tech'))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class LocalProgresoModulo extends Table {
  IntColumn get usuarioId => integer()();
  IntColumn get moduloId => integer()();
  RealColumn get nivelDominio => real().withDefault(const Constant(20))();
  IntColumn get dificultadActual => integer().withDefault(const Constant(1))();
  IntColumn get rachaErrores => integer().withDefault(const Constant(0))();
  TextColumn get estado => text().withDefault(const Constant('EN_PROGRESO'))();
  TextColumn get origen => text().withDefault(const Constant('SERVIDOR'))();

  @override
  Set<Column<Object>> get primaryKey => {usuarioId, moduloId};
}

class LocalGamificacion extends Table {
  IntColumn get usuarioId => integer()();
  IntColumn get xpTotal => integer().withDefault(const Constant(0))();
  IntColumn get nivelActual => integer().withDefault(const Constant(1))();
  IntColumn get rachaDiasActual => integer().withDefault(const Constant(0))();
  IntColumn get mejorRachaDias => integer().withDefault(const Constant(0))();
  TextColumn get ultimaFechaPractica => text().nullable()();
  TextColumn get origen => text().withDefault(const Constant('SERVIDOR'))();

  @override
  Set<Column<Object>> get primaryKey => {usuarioId};
}

class LocalUsuarioInsignias extends Table {
  IntColumn get usuarioId => integer()();
  IntColumn get insigniaId => integer()();
  TextColumn get fechaObtencion => text()();
  TextColumn get origen => text().withDefault(const Constant('SERVIDOR'))();

  @override
  Set<Column<Object>> get primaryKey => {usuarioId, insigniaId};
}

class LocalRecompensasLeccion extends Table {
  IntColumn get usuarioId => integer()();
  IntColumn get leccionId => integer()();
  IntColumn get xpBonus => integer()();
  TextColumn get otorgadoEn => text()();
  TextColumn get origen => text().withDefault(const Constant('SERVIDOR'))();

  @override
  Set<Column<Object>> get primaryKey => {usuarioId, leccionId};
}

class LocalIntentos extends Table {
  TextColumn get uuid => text()();
  IntColumn get servidorId => integer().nullable()();
  IntColumn get usuarioId => integer()();
  IntColumn get ejercicioId => integer()();
  TextColumn get sesionId => text()();
  TextColumn get contexto => text().withDefault(const Constant('LECCION'))();
  IntColumn get opcionId => integer().nullable()();
  TextColumn get ordenOpcionesJson => text().nullable()();
  BoolColumn get esCorrecto => boolean()();
  IntColumn get tiempoRespuestaMs => integer()();
  IntColumn get dificultadAlMomento => integer()();
  RealColumn get dominioAntes => real().withDefault(const Constant(20))();
  RealColumn get dominioDespues => real().withDefault(const Constant(20))();
  IntColumn get xpGanado => integer().withDefault(const Constant(0))();
  TextColumn get fechaIntentoUtc => text()();
  TextColumn get syncStatus =>
      text().withDefault(const Constant('SINCRONIZADO'))();

  @override
  Set<Column<Object>> get primaryKey => {uuid};
}

class LocalOutbox extends Table {
  IntColumn get seq => integer().autoIncrement()();
  TextColumn get opId => text().unique()();
  IntColumn get usuarioId => integer()();
  TextColumn get tipo => text()();
  TextColumn get payloadJson => text()();
  TextColumn get creadoEnUtc => text()();
  TextColumn get estado => text().withDefault(const Constant('PENDIENTE'))();
  IntColumn get reintentos => integer().withDefault(const Constant(0))();
  TextColumn get ultimoError => text().nullable()();
}

class SyncMeta extends Table {
  TextColumn get clave => text()();
  TextColumn get valor => text()();

  @override
  Set<Column<Object>> get primaryKey => {clave};
}

class CacheAnalitica extends Table {
  IntColumn get materiaId => integer()();
  TextColumn get payloadJson => text()();
  TextColumn get obtenidoEn => text()();

  @override
  Set<Column<Object>> get primaryKey => {materiaId};
}

@DriftDatabase(
  tables: [
    LocalPerfiles,
    LocalMaterias,
    LocalModulos,
    LocalLecciones,
    LocalEjercicios,
    LocalOpciones,
    LocalInsignias,
    LocalProgresoModulo,
    LocalGamificacion,
    LocalUsuarioInsignias,
    LocalRecompensasLeccion,
    LocalIntentos,
    LocalOutbox,
    SyncMeta,
    CacheAnalitica,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.e);

  @override
  int get schemaVersion => 1;

  // -------------------------------------------------------------------------
  // Metadatos de sincronización
  // -------------------------------------------------------------------------
  Future<String?> getMeta(String clave) async {
    final row = await (select(syncMeta)
          ..where((t) => t.clave.equals(clave)))
        .getSingleOrNull();
    return row?.valor;
  }

  Future<void> setMeta(String clave, String valor) {
    return into(syncMeta).insertOnConflictUpdate(
      SyncMetaCompanion.insert(clave: clave, valor: valor),
    );
  }

  Future<Map<int, int>> getLocalContentVersions() async {
    final rows = await select(localMaterias).get();
    return {for (final row in rows) row.id: row.versionContenido};
  }

  Future<int> getCursorIntentos() async {
    final raw = await getMeta('cursor_intentos');
    return int.tryParse(raw ?? '') ?? 0;
  }

  Future<void> clearAllData() async {
    await transaction(() async {
      await delete(localOpciones).go();
      await delete(localEjercicios).go();
      await delete(localLecciones).go();
      await delete(localModulos).go();
      await delete(localMaterias).go();
      await delete(localInsignias).go();
      await delete(localProgresoModulo).go();
      await delete(localGamificacion).go();
      await delete(localUsuarioInsignias).go();
      await delete(localRecompensasLeccion).go();
      await delete(localIntentos).go();
      await delete(localOutbox).go();
      await delete(cacheAnalitica).go();
      await delete(localPerfiles).go();
      await delete(syncMeta).go();
    });
  }

  // -------------------------------------------------------------------------
  // Aplicación transaccional de un /api/sync/pull
  // -------------------------------------------------------------------------
  Future<void> applyPullResponse(Map<String, dynamic> data) async {
    final nowIso = DateTime.now().toUtc().toIso8601String();
    final perfilJson = data['perfil'] as Map<String, dynamic>;
    final usuarioId = (perfilJson['id'] as num).toInt();

    await transaction(() async {
      // 1. Metadatos de instancia y cursor
      final instanciaId = data['instancia_id'] as String?;
      if (instanciaId != null) {
        await setMeta('instancia_id', instanciaId);
      }
      final nuevoCursor = (data['nuevo_cursor'] as num?)?.toInt() ?? 0;
      await setMeta('cursor_intentos', nuevoCursor.toString());
      await setMeta('ultimo_pull_ok', nowIso);

      // 2. Perfil activo
      await into(localPerfiles).insertOnConflictUpdate(
        LocalPerfilesCompanion.insert(
          id: Value(usuarioId),
          rolId: (perfilJson['rol_id'] as num).toInt(),
          rol: perfilJson['rol'] as String? ?? 'ESTUDIANTE',
          nombreCompleto: perfilJson['nombre_completo'] as String,
          correo: Value(perfilJson['correo'] as String? ?? ''),
          activo: Value(perfilJson['activo'] as bool? ?? true),
        ),
      );

      // 3. Purgar materias removidas (desinscritas o desactivadas)
      final removidas = (data['materias_removidas'] as List<dynamic>? ?? const [])
          .map((e) => (e as num).toInt())
          .toList(growable: false);
      for (final materiaId in removidas) {
        await _deleteMateriaContent(materiaId);
        await (delete(localMaterias)..where((t) => t.id.equals(materiaId))).go();
      }

      // 4. Upsert materias activas
      final materias = data['materias'] as List<dynamic>? ?? const [];
      final activeIds = <int>{};
      for (final item in materias) {
        final m = item as Map<String, dynamic>;
        final id = (m['id'] as num).toInt();
        activeIds.add(id);
        await into(localMaterias).insertOnConflictUpdate(
          LocalMateriasCompanion.insert(
            id: Value(id),
            docenteId: (m['docente_id'] as num).toInt(),
            docenteNombre: Value(m['docente_nombre'] as String?),
            nombre: m['nombre'] as String,
            descripcion: Value(m['descripcion'] as String? ?? ''),
            codigoAcceso: Value(m['codigo_acceso'] as String? ?? ''),
            periodoAcademico: Value(m['periodo_academico'] as String? ?? ''),
            icono: Value(m['icono'] as String? ?? 'menu_book'),
            color: Value(m['color'] as String? ?? '#5A5BD6'),
            activa: Value(m['activa'] as bool? ?? true),
            versionContenido:
                Value((m['version_contenido'] as num?)?.toInt() ?? 1),
            estudiantesInscritos:
                Value((m['estudiantes_inscritos'] as num?)?.toInt() ?? 0),
            dominioPromedio:
                Value((m['dominio_promedio'] as num?)?.toDouble() ?? 0),
            estudiantesActivosHoy:
                Value((m['estudiantes_activos_hoy'] as num?)?.toInt() ?? 0),
            totalIntentos: Value((m['total_intentos'] as num?)?.toInt() ?? 0),
            porcentajeAcierto:
                Value((m['porcentaje_acierto'] as num?)?.toDouble() ?? 0),
            sincronizadoEn: Value(nowIso),
          ),
        );
      }

      // Si había materias locales que ya no están activas, limpiarlas también.
      final existingMaterias = await select(localMaterias).get();
      for (final localMat in existingMaterias) {
        if (!activeIds.contains(localMat.id)) {
          await _deleteMateriaContent(localMat.id);
          await (delete(localMaterias)..where((t) => t.id.equals(localMat.id)))
              .go();
        }
      }

      // 5. Reemplazar contenido de materias cuya versión cambió
      final contenido = data['contenido'] as Map<String, dynamic>? ?? const {};
      for (final entry in contenido.entries) {
        final materiaId = int.parse(entry.key);
        final pack = entry.value as Map<String, dynamic>;
        await _deleteMateriaContent(materiaId);

        final modulos = pack['modulos'] as List<dynamic>? ?? const [];
        final lecciones = pack['lecciones'] as List<dynamic>? ?? const [];
        final ejercicios = pack['ejercicios'] as List<dynamic>? ?? const [];
        final opciones = pack['opciones'] as List<dynamic>? ?? const [];

        await batch((b) {
          b.insertAllOnConflictUpdate(
            localModulos,
            modulos.map((raw) {
              final item = raw as Map<String, dynamic>;
              return LocalModulosCompanion.insert(
                id: Value((item['id'] as num).toInt()),
                materiaId: (item['materia_id'] as num).toInt(),
                titulo: item['titulo'] as String,
                descripcion: Value(item['descripcion'] as String? ?? ''),
                orden: (item['orden'] as num).toInt(),
                icono: Value(item['icono'] as String? ?? 'layers'),
                activo: Value(item['activo'] as bool? ?? true),
              );
            }).toList(growable: false),
          );
          b.insertAllOnConflictUpdate(
            localLecciones,
            lecciones.map((raw) {
              final item = raw as Map<String, dynamic>;
              return LocalLeccionesCompanion.insert(
                id: Value((item['id'] as num).toInt()),
                moduloId: (item['modulo_id'] as num).toInt(),
                titulo: item['titulo'] as String,
                resumenTeorico: Value(item['resumen_teorico'] as String?),
                orden: (item['orden'] as num).toInt(),
                xpRecompensa:
                    Value((item['xp_recompensa'] as num?)?.toInt() ?? 20),
                activo: Value(item['activo'] as bool? ?? true),
              );
            }).toList(growable: false),
          );
          b.insertAllOnConflictUpdate(
            localEjercicios,
            ejercicios.map((raw) {
              final item = raw as Map<String, dynamic>;
              return LocalEjerciciosCompanion.insert(
                id: Value((item['id'] as num).toInt()),
                leccionId: (item['leccion_id'] as num).toInt(),
                tipoEjercicio: item['tipo_ejercicio'] as String,
                nivelDificultad: (item['nivel_dificultad'] as num).toInt(),
                enunciado: item['enunciado'] as String,
                fragmentoCodigo: Value(item['fragmento_codigo'] as String?),
                tiempoEstimadoSeg:
                    Value((item['tiempo_estimado_seg'] as num?)?.toInt() ?? 30),
                explicacionPedagogica: item['explicacion_pedagogica'] as String,
                activo: Value(item['activo'] as bool? ?? true),
              );
            }).toList(growable: false),
          );
          b.insertAllOnConflictUpdate(
            localOpciones,
            opciones.map((raw) {
              final item = raw as Map<String, dynamic>;
              return LocalOpcionesCompanion.insert(
                id: Value((item['id'] as num).toInt()),
                ejercicioId: (item['ejercicio_id'] as num).toInt(),
                textoOpcion: item['texto_opcion'] as String,
                esCorrecta: Value(item['es_correcta'] as bool? ?? false),
                ordenCorrecto: Value((item['orden_correcto'] as num?)?.toInt()),
              );
            }).toList(growable: false),
          );
        });
      }

      // 6. Catálogo de insignias
      final catalogo = data['catalogo_insignias'] as List<dynamic>? ?? const [];
      if (catalogo.isNotEmpty) {
        await batch((b) {
          b.insertAllOnConflictUpdate(
            localInsignias,
            catalogo.map((raw) {
              final item = raw as Map<String, dynamic>;
              return LocalInsigniasCompanion.insert(
                id: Value((item['id'] as num).toInt()),
                codigo: item['codigo'] as String,
                nombre: item['nombre'] as String,
                descripcion: item['descripcion'] as String,
                icono: Value(item['icono'] as String? ?? 'military_tech'),
              );
            }).toList(growable: false),
          );
        });
      }

      // 7. Estado del usuario (servidor autoritativo)
      final estado = data['estado'] as Map<String, dynamic>? ?? const {};
      final progresoList = estado['progreso'] as List<dynamic>? ?? const [];
      await (delete(localProgresoModulo)
            ..where((t) => t.usuarioId.equals(usuarioId)))
          .go();
      if (progresoList.isNotEmpty) {
        await batch((b) {
          b.insertAllOnConflictUpdate(
            localProgresoModulo,
            progresoList.map((raw) {
              final p = raw as Map<String, dynamic>;
              return LocalProgresoModuloCompanion.insert(
                usuarioId: (p['usuario_id'] as num).toInt(),
                moduloId: (p['modulo_id'] as num).toInt(),
                nivelDominio:
                    Value((p['nivel_dominio'] as num?)?.toDouble() ?? 20),
                dificultadActual:
                    Value((p['dificultad_actual'] as num?)?.toInt() ?? 1),
                rachaErrores: Value(
                  (p['racha_errores_consecutivos'] as num?)?.toInt() ?? 0,
                ),
                estado: Value(p['estado'] as String? ?? 'EN_PROGRESO'),
                origen: const Value('SERVIDOR'),
              );
            }).toList(growable: false),
          );
        });
      }

      final gam = estado['gamificacion'] as Map<String, dynamic>?;
      if (gam != null) {
        await into(localGamificacion).insertOnConflictUpdate(
          LocalGamificacionCompanion.insert(
            usuarioId: Value((gam['usuario_id'] as num).toInt()),
            xpTotal: Value((gam['xp_total'] as num?)?.toInt() ?? 0),
            nivelActual: Value((gam['nivel_actual'] as num?)?.toInt() ?? 1),
            rachaDiasActual:
                Value((gam['racha_dias_actual'] as num?)?.toInt() ?? 0),
            mejorRachaDias:
                Value((gam['mejor_racha_dias'] as num?)?.toInt() ?? 0),
            ultimaFechaPractica: Value(gam['ultima_fecha_practica'] as String?),
            origen: const Value('SERVIDOR'),
          ),
        );
      }

      final usrInsignias = estado['insignias'] as List<dynamic>? ?? const [];
      await (delete(localUsuarioInsignias)
            ..where((t) => t.usuarioId.equals(usuarioId)))
          .go();
      if (usrInsignias.isNotEmpty) {
        await batch((b) {
          b.insertAllOnConflictUpdate(
            localUsuarioInsignias,
            usrInsignias.map((raw) {
              final item = raw as Map<String, dynamic>;
              return LocalUsuarioInsigniasCompanion.insert(
                usuarioId: usuarioId,
                insigniaId: (item['insignia_id'] as num).toInt(),
                fechaObtencion: item['fecha_obtencion'] as String? ?? nowIso,
                origen: const Value('SERVIDOR'),
              );
            }).toList(growable: false),
          );
        });
      }

      final recompensas = estado['recompensas'] as List<dynamic>? ?? const [];
      await (delete(localRecompensasLeccion)
            ..where((t) => t.usuarioId.equals(usuarioId)))
          .go();
      if (recompensas.isNotEmpty) {
        await batch((b) {
          b.insertAllOnConflictUpdate(
            localRecompensasLeccion,
            recompensas.map((raw) {
              final item = raw as Map<String, dynamic>;
              return LocalRecompensasLeccionCompanion.insert(
                usuarioId: usuarioId,
                leccionId: (item['leccion_id'] as num).toInt(),
                xpBonus: (item['xp_bonus'] as num).toInt(),
                otorgadoEn: item['otorgado_en'] as String? ?? nowIso,
                origen: const Value('SERVIDOR'),
              );
            }).toList(growable: false),
          );
        });
      }

      // 8. Delta de intentos (deduplicado por uuid)
      final intentos = data['intentos'] as List<dynamic>? ?? const [];
      if (intentos.isNotEmpty) {
        await batch((b) {
          b.insertAllOnConflictUpdate(
            localIntentos,
            intentos.map((raw) {
              final item = raw as Map<String, dynamic>;
              return LocalIntentosCompanion.insert(
                uuid: item['uuid'] as String,
                servidorId: Value((item['id'] as num?)?.toInt()),
                usuarioId: (item['usuario_id'] as num).toInt(),
                ejercicioId: (item['ejercicio_id'] as num).toInt(),
                sesionId: item['sesion_id'] as String,
                contexto: Value(item['contexto'] as String? ?? 'LECCION'),
                esCorrecto: item['es_correcto'] as bool,
                tiempoRespuestaMs: (item['tiempo_respuesta_ms'] as num).toInt(),
                dificultadAlMomento:
                    (item['dificultad_al_momento'] as num).toInt(),
                dominioAntes:
                    Value((item['dominio_antes'] as num?)?.toDouble() ?? 20),
                dominioDespues:
                    Value((item['dominio_despues'] as num?)?.toDouble() ?? 20),
                xpGanado: Value((item['xp_ganado'] as num?)?.toInt() ?? 0),
                fechaIntentoUtc: item['fecha_intento'] as String,
                syncStatus: const Value('SINCRONIZADO'),
              );
            }).toList(growable: false),
          );
        });
      }
    });
  }

  Future<void> _deleteMateriaContent(int materiaId) async {
    final moduloRows = await (select(localModulos)
          ..where((t) => t.materiaId.equals(materiaId)))
        .get();
    final moduloIds = moduloRows.map((m) => m.id).toList(growable: false);
    if (moduloIds.isEmpty) return;

    final leccionRows = await (select(localLecciones)
          ..where((t) => t.moduloId.isIn(moduloIds)))
        .get();
    final leccionIds = leccionRows.map((l) => l.id).toList(growable: false);

    if (leccionIds.isNotEmpty) {
      final ejRows = await (select(localEjercicios)
            ..where((t) => t.leccionId.isIn(leccionIds)))
          .get();
      final ejIds = ejRows.map((e) => e.id).toList(growable: false);
      if (ejIds.isNotEmpty) {
        await (delete(localOpciones)
              ..where((t) => t.ejercicioId.isIn(ejIds)))
            .go();
      }
      await (delete(localEjercicios)
            ..where((t) => t.leccionId.isIn(leccionIds)))
          .go();
    }

    await (delete(localLecciones)..where((t) => t.moduloId.isIn(moduloIds)))
        .go();
    await (delete(localModulos)..where((t) => t.materiaId.equals(materiaId)))
        .go();
  }
}
