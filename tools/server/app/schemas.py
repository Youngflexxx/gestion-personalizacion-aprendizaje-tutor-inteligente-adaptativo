"""Modelos de entrada de la API de Solzen."""

from __future__ import annotations

from typing import Literal

from pydantic import BaseModel, Field

RolNombre = Literal["ESTUDIANTE", "DOCENTE"]
TipoEjercicio = Literal[
    "MULTIPLE_CHOICE", "TRUE_FALSE", "FILL_SQL", "ORDER_QUERY"
]
Contexto = Literal["LECCION", "REPASO"]


class PerfilCreate(BaseModel):
    nombre_completo: str = Field(min_length=2, max_length=120)
    rol: RolNombre


class MateriaCreate(BaseModel):
    docente_id: int
    nombre: str = Field(min_length=2, max_length=120)
    descripcion: str = ""
    codigo_acceso: str = Field(min_length=3, max_length=30)
    periodo_academico: str = ""
    icono: str = "menu_book"
    color: str = "#5A5BD6"


class MateriaUpdate(BaseModel):
    nombre: str | None = None
    descripcion: str | None = None
    periodo_academico: str | None = None
    icono: str | None = None
    color: str | None = None
    activa: bool | None = None


class UnirseRequest(BaseModel):
    estudiante_id: int
    codigo_acceso: str


class ModuloCreate(BaseModel):
    titulo: str = Field(min_length=2, max_length=120)
    descripcion: str = ""
    orden: int | None = Field(default=None, ge=1)
    icono: str = "layers"


class ModuloUpdate(BaseModel):
    titulo: str | None = None
    descripcion: str | None = None
    orden: int | None = Field(default=None, ge=1)
    icono: str | None = None
    activo: bool | None = None


class LeccionCreate(BaseModel):
    titulo: str = Field(min_length=2, max_length=150)
    resumen_teorico: str | None = None
    orden: int | None = Field(default=None, ge=1)
    xp_recompensa: int = Field(default=20, ge=0)


class LeccionUpdate(BaseModel):
    titulo: str | None = None
    resumen_teorico: str | None = None
    orden: int | None = Field(default=None, ge=1)
    xp_recompensa: int | None = Field(default=None, ge=0)
    activo: bool | None = None


class OpcionCreate(BaseModel):
    id: int | None = None
    texto_opcion: str = Field(min_length=1)
    es_correcta: bool = False
    orden_correcto: int | None = Field(default=None, ge=1)


class EjercicioCreate(BaseModel):
    tipo_ejercicio: TipoEjercicio
    nivel_dificultad: int = Field(ge=1, le=5)
    enunciado: str = Field(min_length=4)
    fragmento_codigo: str | None = None
    tiempo_estimado_seg: int = Field(default=30, gt=0)
    explicacion_pedagogica: str = Field(min_length=4)
    opciones: list[OpcionCreate]


class IntentoCreate(BaseModel):
    usuario_id: int
    ejercicio_id: int
    sesion_id: str
    contexto: Contexto = "LECCION"
    tiempo_respuesta_ms: int = Field(gt=0)
    opcion_id: int | None = None
    orden_opciones: list[int] | None = None
    uuid: str | None = None


class FinalizarRequest(BaseModel):
    usuario_id: int
    leccion_id: int
    contexto: Contexto = "LECCION"
    vidas_restantes: int = 0


class FinalizarRepasoRequest(BaseModel):
    usuario_id: int
    vidas_restantes: int = 0
