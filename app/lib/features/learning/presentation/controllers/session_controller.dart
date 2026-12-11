import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/network/api_exception.dart';
import '../../data/learning_repository.dart';
import '../../domain/sesion.dart';

/// Estado de una sesión de lección o repaso.
class SessionState {
  const SessionState({
    required this.sesion,
    required this.cola,
    required this.index,
    required this.opcionSeleccionada,
    required this.orden,
    required this.verificada,
    required this.resultado,
    required this.vidas,
    required this.xpSesion,
    required this.respondidos,
    required this.correctos,
    required this.error,
    required this.finalizando,
    required this.resumen,
  });

  final SesionLeccion sesion;
  final List<EjercicioSesion> cola;
  final int index;
  final int? opcionSeleccionada;
  final List<int> orden;
  final bool verificada;
  final ResultadoIntento? resultado;
  final int vidas;
  final int xpSesion;
  final int respondidos;
  final int correctos;
  final String? error;
  final bool finalizando;
  final ResumenSesion? resumen;

  EjercicioSesion get ejercicio => cola[index];
  int get total => cola.length;
  int get objetivo =>
      resultado?.decision.dificultadObjetivo ?? sesion.dificultadObjetivo;
  bool get refuerzoActivo => resultado?.decision.refuerzo ?? sesion.refuerzo;
  bool get esUltimo => index >= total - 1;
  bool get sinVidas => vidas <= 0;
  bool get finalizado => resumen != null;

  double get progreso {
    if (total == 0) return 0;
    return ((index + 1) / total).clamp(0, 1);
  }

  bool get puedeComprobar {
    if (verificada || finalizando || finalizado) return false;
    if (ejercicio.esOrdenar) {
      return orden.length == ejercicio.opciones.length;
    }
    return opcionSeleccionada != null;
  }

  SessionState copyWith({
    List<EjercicioSesion>? cola,
    int? index,
    Object? opcionSeleccionada = _unset,
    List<int>? orden,
    bool? verificada,
    Object? resultado = _unset,
    int? vidas,
    int? xpSesion,
    int? respondidos,
    int? correctos,
    Object? error = _unset,
    bool? finalizando,
    Object? resumen = _unset,
  }) {
    return SessionState(
      sesion: sesion,
      cola: cola ?? this.cola,
      index: index ?? this.index,
      opcionSeleccionada: identical(opcionSeleccionada, _unset)
          ? this.opcionSeleccionada
          : opcionSeleccionada as int?,
      orden: orden ?? this.orden,
      verificada: verificada ?? this.verificada,
      resultado: identical(resultado, _unset)
          ? this.resultado
          : resultado as ResultadoIntento?,
      vidas: vidas ?? this.vidas,
      xpSesion: xpSesion ?? this.xpSesion,
      respondidos: respondidos ?? this.respondidos,
      correctos: correctos ?? this.correctos,
      error: identical(error, _unset) ? this.error : error as String?,
      finalizando: finalizando ?? this.finalizando,
      resumen:
          identical(resumen, _unset) ? this.resumen : resumen as ResumenSesion?,
    );
  }

  static const Object _unset = Object();
}

/// Orquesta la sesión: temporizador, respuestas, vidas y cierre.
class SessionController extends ChangeNotifier {
  factory SessionController({
    required LearningRepository repository,
    required int usuarioId,
    required SesionLeccion sesion,
    VoidCallback? onDataChanged,
  }) {
    final cola = _ordenarCola(
      sesion.ejercicios,
      sesion.dificultadObjetivo,
    );
    return SessionController._(
      repository: repository,
      usuarioId: usuarioId,
      sesion: sesion,
      cola: cola,
      onDataChanged: onDataChanged,
    );
  }

  SessionController._({
    required LearningRepository repository,
    required int usuarioId,
    required SesionLeccion sesion,
    required List<EjercicioSesion> cola,
    required VoidCallback? onDataChanged,
  })  : _repository = repository,
        _usuarioId = usuarioId,
        _onDataChanged = onDataChanged,
        _sesionId = const Uuid().v4(),
        _state = SessionState(
          sesion: sesion,
          cola: cola,
          index: 0,
          opcionSeleccionada: null,
          orden: cola.isEmpty
              ? const []
              : cola.first.opciones
                  .map((option) => option.id)
                  .toList(growable: false),
          verificada: false,
          resultado: null,
          vidas: AppConfig.vidasPorLeccion,
          xpSesion: 0,
          respondidos: 0,
          correctos: 0,
          error: null,
          finalizando: false,
          resumen: null,
        ) {
    _stopwatch.start();
  }

  final LearningRepository _repository;
  final int _usuarioId;
  final String _sesionId;
  final VoidCallback? _onDataChanged;
  final Stopwatch _stopwatch = Stopwatch();
  final List<IntentoResumen> _intentos = [];
  SessionState _state;

  SessionState get state => _state;

  static List<EjercicioSesion> _ordenarCola(
    List<EjercicioSesion> ejercicios,
    int target,
  ) {
    final groups = <int, List<EjercicioSesion>>{};
    for (final ejercicio in ejercicios) {
      final distance = (ejercicio.dificultad - target).abs();
      groups.putIfAbsent(distance, () => []).add(ejercicio);
    }
    final keys = groups.keys.toList()..sort();
    final result = <EjercicioSesion>[];
    for (final key in keys) {
      final group = groups[key]!..shuffle();
      result.addAll(group);
    }
    return result;
  }

  void _set(SessionState next) {
    _state = next;
    notifyListeners();
  }

  void seleccionarOpcion(int opcionId) {
    if (_state.verificada || _state.finalizado) return;
    _set(_state.copyWith(opcionSeleccionada: opcionId));
  }

  void moverOrden(int oldIndex, int newIndex) {
    if (_state.verificada || _state.finalizado) return;
    final list = List<int>.of(_state.orden);
    if (newIndex > oldIndex) newIndex -= 1;
    final item = list.removeAt(oldIndex);
    list.insert(newIndex, item);
    _set(_state.copyWith(orden: list));
  }

  Future<void> comprobar() async {
    if (!_state.puedeComprobar) return;
    final ejercicio = _state.ejercicio;
    _stopwatch.stop();
    final tiempoMs = math.max(1, _stopwatch.elapsedMilliseconds);
    try {
      final resultado = await _repository.recordAttempt(
        usuarioId: _usuarioId,
        ejercicioId: ejercicio.id,
        sesionId: _sesionId,
        tiempoRespuestaMs: tiempoMs,
        contexto: _state.sesion.esRepaso ? 'REPASO' : 'LECCION',
        opcionId: ejercicio.esOrdenar ? null : _state.opcionSeleccionada,
        ordenOpciones: ejercicio.esOrdenar ? _state.orden : null,
      );
      _intentos.add(
        IntentoResumen(
          ejercicioId: ejercicio.id,
          enunciado: ejercicio.enunciado,
          esCorrecto: resultado.esCorrecto,
          tiempoRespuestaMs: tiempoMs,
          dificultad: ejercicio.dificultad,
          explicacion: resultado.explicacion,
          respuestaCorrecta: resultado.respuestaCorrecta,
        ),
      );
      final vidas =
          resultado.esCorrecto ? _state.vidas : math.max(0, _state.vidas - 1);
      _set(
        _state.copyWith(
          verificada: true,
          resultado: resultado,
          vidas: vidas,
          xpSesion: _state.xpSesion + resultado.decision.xpGanado,
          respondidos: _state.respondidos + 1,
          correctos: _state.correctos + (resultado.esCorrecto ? 1 : 0),
          error: null,
        ),
      );
      _onDataChanged?.call();
    } on ApiException catch (error) {
      _stopwatch.start();
      _set(_state.copyWith(error: error.message));
    } catch (error) {
      _stopwatch.start();
      _set(_state.copyWith(error: 'No se pudo registrar la respuesta: $error'));
    }
  }

  Future<void> continuar() async {
    if (!_state.verificada) return;
    if (_state.sinVidas || _state.esUltimo) {
      await finalizar();
      return;
    }
    final nextIndex = _state.index + 1;
    final target =
        _state.resultado?.decision.dificultadObjetivo ?? _state.objetivo;
    final head = _state.cola.sublist(0, nextIndex);
    final tail = _ordenarCola(_state.cola.sublist(nextIndex), target);
    final next = tail.first;
    _stopwatch
      ..reset()
      ..start();
    _set(
      _state.copyWith(
        cola: [...head, ...tail],
        index: nextIndex,
        opcionSeleccionada: null,
        orden: next.opciones.map((option) => option.id).toList(growable: false),
        verificada: false,
        resultado: null,
        error: null,
      ),
    );
  }

  Future<void> finalizar() async {
    if (_state.finalizando || _state.finalizado) return;
    _set(_state.copyWith(finalizando: true, error: null));
    try {
      final resumen = _state.sesion.esRepaso
          ? await _repository.finalizeReviewSession(
              sesionId: _sesionId,
              usuarioId: _usuarioId,
              materiaId: _state.sesion.materiaId,
              materiaNombre: _state.sesion.materiaNombre,
              vidasRestantes: _state.vidas,
            )
          : await _repository.finalizeLessonSession(
              sesionId: _sesionId,
              usuarioId: _usuarioId,
              leccionId: _state.sesion.leccion?.id ?? 0,
              vidasRestantes: _state.vidas,
            );
      _set(_state.copyWith(finalizando: false, resumen: resumen));
      _onDataChanged?.call();
    } on ApiException catch (error) {
      _setFallback(error.message);
    } catch (error) {
      _setFallback('No se pudo cerrar la sesión: $error');
    }
  }

  void _setFallback(String error) {
    final resumen = _resumenLocal();
    _set(
      _state.copyWith(
        finalizando: false,
        resumen: resumen,
        error: error,
      ),
    );
    _onDataChanged?.call();
  }

  ResumenSesion _resumenLocal() {
    final total = _state.sesion.ejercicios.length;
    final aciertos = _intentos.where((intento) => intento.esCorrecto).length;
    final completada =
        total > 0 && _intentos.length == total && aciertos == total;
    final ultimo = _state.resultado;
    return ResumenSesion(
      sesionId: _sesionId,
      usuarioId: _usuarioId,
      leccion: _state.sesion.leccion,
      materiaId: _state.sesion.materiaId,
      materiaNombre: _state.sesion.materiaNombre,
      leccionCompletada: completada,
      xpSesion: _state.xpSesion,
      xpBonus: 0,
      xpTotal: _state.xpSesion,
      respuestasTotales: _intentos.length,
      respuestasCorrectas: aciertos,
      dominioAntes: _state.sesion.dominioActual,
      dominioDespues:
          ultimo?.decision.dominioActual ?? _state.sesion.dominioActual,
      dificultadAntes: _state.sesion.dificultadObjetivo,
      dificultadDespues: ultimo?.decision.dificultadObjetivo ??
          _state.sesion.dificultadObjetivo,
      vidasRestantes: _state.vidas,
      intentos: List<IntentoResumen>.of(_intentos),
      nuevasInsignias: const [],
      gamificacion: ultimo?.gamificacion ??
          const GamificacionResumen(
            xpTotal: 0,
            nivelActual: 1,
            rachaDiasActual: 0,
            mejorRachaDias: 0,
          ),
      guardadoPendiente: true,
    );
  }

  @override
  void dispose() {
    _stopwatch.stop();
    super.dispose();
  }
}
