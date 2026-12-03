"""Genera database/03_seed.sql para Solzen.

El contenido curricular vive aquí para poder mantenerlo y regenerar el seed.
El SQL generado es el que consume el servidor portable.
"""

from __future__ import annotations

import uuid
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
OUTPUT = ROOT / "database" / "03_seed.sql"


def mc(correct: str, *wrong: str) -> list[tuple[str, bool]]:
    return [(correct, True), *[(item, False) for item in wrong]]


def tf(correct_is_true: bool) -> list[tuple[str, bool]]:
    if correct_is_true:
        return [("Verdadero", True), ("Falso", False)]
    return [("Verdadero", False), ("Falso", True)]


def order_blocks(*blocks: str) -> list[tuple[str, bool, int]]:
    return [(text, False, index + 1) for index, text in enumerate(blocks)]


# ---------------------------------------------------------------------------
# Contenido curricular
# ---------------------------------------------------------------------------
MODULES = [
    {
        "id": 1,
        "materia_id": 1,
        "titulo": "Fundamentos de BD y SGBD",
        "descripcion": (
            "Datos vs. información, arquitectura de un SGBD y modelos de "
            "bases de datos."
        ),
        "orden": 1,
        "icono": "storage",
        "lessons": [
            {
                "id": 1,
                "titulo": "Datos, información y bases de datos",
                "resumen": (
                    "Un dato es un hecho sin contexto; la información surge al "
                    "procesarlo. Una base de datos organiza datos relacionados "
                    "y un SGBD los administra con integridad."
                ),
                "orden": 1,
                "xp": 20,
                "exercises": [
                    {
                        "key": "m1l1e1",
                        "tipo": "MULTIPLE_CHOICE",
                        "dif": 1,
                        "enunciado": "¿Qué es un dato?",
                        "fragmento": None,
                        "tiempo": 25,
                        "explicacion": (
                            "Un dato es la representación simbólica de un hecho "
                            "(por ejemplo, «18»). Solo se convierte en información "
                            "cuando se procesa y se le da contexto."
                        ),
                        "opciones": mc(
                            "Un hecho o valor sin contexto que aún no se ha interpretado.",
                            "Una conclusión lista para tomar decisiones.",
                            "Un conjunto de tablas relacionadas.",
                            "Un programa que administra archivos.",
                        ),
                    },
                    {
                        "key": "m1l1e2",
                        "tipo": "TRUE_FALSE",
                        "dif": 1,
                        "enunciado": (
                            "Una base de datos es un conjunto organizado de datos "
                            "relacionados que permite almacenarlos y consultarlos "
                            "de forma estructurada."
                        ),
                        "fragmento": None,
                        "tiempo": 20,
                        "explicacion": (
                            "Una base de datos organiza datos relacionados y "
                            "facilita su almacenamiento, búsqueda y actualización; "
                            "el SGBD es el software que la administra."
                        ),
                        "opciones": tf(True),
                    },
                    {
                        "key": "m1l1e3",
                        "tipo": "MULTIPLE_CHOICE",
                        "dif": 2,
                        "enunciado": (
                            "¿Cuál es la diferencia principal entre dato e "
                            "información?"
                        ),
                        "fragmento": None,
                        "tiempo": 30,
                        "explicacion": (
                            "Los datos son la materia prima; la información es el "
                            "resultado de procesarlos y contextualizarlos para que "
                            "sean útiles en una decisión."
                        ),
                        "opciones": mc(
                            "La información es el resultado de procesar datos con contexto y propósito.",
                            "El dato siempre es numérico y la información siempre es textual.",
                            "La información se almacena y el dato no puede almacenarse.",
                            "No existe diferencia: son sinónimos exactos.",
                        ),
                    },
                    {
                        "key": "m1l1e4",
                        "tipo": "MULTIPLE_CHOICE",
                        "dif": 2,
                        "enunciado": (
                            "¿Cuál de las siguientes NO es una ventaja de usar una "
                            "base de datos frente a archivos sueltos?"
                        ),
                        "fragmento": None,
                        "tiempo": 35,
                        "explicacion": (
                            "Duplicar datos es precisamente el problema que una base "
                            "de datos busca evitar. Reducir redundancia, compartir "
                            "datos y garantizar integridad sí son ventajas reales."
                        ),
                        "opciones": mc(
                            "Duplicar la información en cada área de la organización.",
                            "Reducir la redundancia y las inconsistencias.",
                            "Compartir datos entre varias aplicaciones.",
                            "Garantizar integridad mediante restricciones.",
                        ),
                    },
                    {
                        "key": "m1l1e5",
                        "tipo": "TRUE_FALSE",
                        "dif": 3,
                        "enunciado": (
                            "En un archivo de texto plano, el sistema operativo "
                            "garantiza automáticamente la integridad referencial "
                            "entre registros."
                        ),
                        "fragmento": None,
                        "tiempo": 30,
                        "explicacion": (
                            "Los archivos planos no tienen un motor que valide "
                            "relaciones. La integridad referencial se logra con "
                            "restricciones de clave foránea en un SGBD relacional."
                        ),
                        "opciones": tf(False),
                    },
                ],
            },
            {
                "id": 2,
                "titulo": "Arquitectura y componentes de un SGBD",
                "resumen": (
                    "El SGBD incluye gestor de almacenamiento, procesador de "
                    "consultas, optimizador, gestor de transacciones y catálogo "
                    "de metadatos. Su meta es garantizar ACID y acceso eficiente."
                ),
                "orden": 2,
                "xp": 25,
                "exercises": [
                    {
                        "key": "m1l2e1",
                        "tipo": "MULTIPLE_CHOICE",
                        "dif": 1,
                        "enunciado": "¿Qué significa la sigla SGBD?",
                        "fragmento": None,
                        "tiempo": 20,
                        "explicacion": (
                            "SGBD significa Sistema Gestor de Bases de Datos "
                            "(DBMS en inglés). Es el software que define, "
                            "administra y consulta la base de datos."
                        ),
                        "opciones": mc(
                            "Sistema Gestor de Bases de Datos.",
                            "Sistema General de Bloques de Datos.",
                            "Servidor Gráfico de Bases Dinámicas.",
                            "Secuencia de Gestión Básica de Datos.",
                        ),
                    },
                    {
                        "key": "m1l2e2",
                        "tipo": "TRUE_FALSE",
                        "dif": 1,
                        "enunciado": (
                            "El SGBD es el software que permite definir, "
                            "administrar y consultar una base de datos."
                        ),
                        "fragmento": None,
                        "tiempo": 20,
                        "explicacion": (
                            "El SGBD actúa como intermediario entre los usuarios "
                            "o aplicaciones y los datos almacenados."
                        ),
                        "opciones": tf(True),
                    },
                    {
                        "key": "m1l2e3",
                        "tipo": "MULTIPLE_CHOICE",
                        "dif": 2,
                        "enunciado": (
                            "¿Qué componente del SGBD interpreta una consulta SQL "
                            "y elige un plan de ejecución eficiente?"
                        ),
                        "fragmento": None,
                        "tiempo": 30,
                        "explicacion": (
                            "El optimizador analiza alternativas de acceso "
                            "(índices, orden de JOIN, etc.) y selecciona el plan "
                            "con menor costo estimado."
                        ),
                        "opciones": mc(
                            "El optimizador (planificador) de consultas.",
                            "El gestor de almacenamiento.",
                            "El catálogo de usuarios.",
                            "El compilador del lenguaje anfitrión.",
                        ),
                    },
                    {
                        "key": "m1l2e4",
                        "tipo": "FILL_SQL",
                        "dif": 2,
                        "enunciado": (
                            "Completa la cláusula que permite filtrar filas en una "
                            "consulta SQL."
                        ),
                        "fragmento": "SELECT * FROM estudiantes ___ nivel = 3;",
                        "tiempo": 30,
                        "explicacion": (
                            "WHERE filtra filas antes de agrupar. HAVING filtra "
                            "grupos después de GROUP BY."
                        ),
                        "opciones": mc("WHERE", "GROUP BY", "ORDER BY", "HAVING"),
                    },
                    {
                        "key": "m1l2e5",
                        "tipo": "MULTIPLE_CHOICE",
                        "dif": 3,
                        "enunciado": (
                            "¿Cuál es la función principal del gestor de "
                            "transacciones de un SGBD?"
                        ),
                        "fragmento": None,
                        "tiempo": 35,
                        "explicacion": (
                            "El gestor de transacciones asegura atomicidad, "
                            "consistencia, aislamiento y durabilidad (ACID), "
                            "incluso ante fallos o concurrencia."
                        ),
                        "opciones": mc(
                            "Garantizar las propiedades ACID de cada transacción.",
                            "Diseñar el modelo entidad-relación.",
                            "Construir la interfaz gráfica de la aplicación.",
                            "Comprimir los archivos de respaldo.",
                        ),
                    },
                ],
            },
            {
                "id": 3,
                "titulo": "Modelos de bases de datos",
                "resumen": (
                    "El modelo relacional usa tablas, filas y columnas. Existen "
                    "también modelos jerárquicos, en red, orientados a documentos "
                    "y a grafos, cada uno con ventajas según el dominio."
                ),
                "orden": 3,
                "xp": 30,
                "exercises": [
                    {
                        "key": "m1l3e1",
                        "tipo": "MULTIPLE_CHOICE",
                        "dif": 1,
                        "enunciado": "¿Qué representa el modelo relacional?",
                        "fragmento": None,
                        "tiempo": 25,
                        "explicacion": (
                            "El modelo relacional, propuesto por E. F. Codd, "
                            "organiza los datos en relaciones (tablas) y usa "
                            "álgebra relacional para consultarlos."
                        ),
                        "opciones": mc(
                            "Datos organizados en tablas (relaciones) con filas y columnas.",
                            "Documentos JSON anidados sin esquema.",
                            "Grafos de nodos y aristas.",
                            "Archivos XML estrictamente jerárquicos.",
                        ),
                    },
                    {
                        "key": "m1l3e2",
                        "tipo": "TRUE_FALSE",
                        "dif": 1,
                        "enunciado": (
                            "En el modelo relacional, una fila representa una "
                            "entidad o registro y una columna representa un "
                            "atributo."
                        ),
                        "fragmento": None,
                        "tiempo": 20,
                        "explicacion": (
                            "Cada fila (tupla) es una instancia de la entidad y "
                            "cada columna (atributo) describe una propiedad de esa "
                            "entidad."
                        ),
                        "opciones": tf(True),
                    },
                    {
                        "key": "m1l3e3",
                        "tipo": "MULTIPLE_CHOICE",
                        "dif": 2,
                        "enunciado": (
                            "¿Qué tipo de modelo de datos organiza la información "
                            "en documentos con estructura flexible?"
                        ),
                        "fragmento": None,
                        "tiempo": 30,
                        "explicacion": (
                            "Los modelos orientados a documentos, como MongoDB, "
                            "guardan documentos semiestructurados (JSON/BSON) sin "
                            "un esquema rígido de tablas."
                        ),
                        "opciones": mc(
                            "Orientado a documentos (NoSQL).",
                            "Relacional.",
                            "Jerárquico.",
                            "En red.",
                        ),
                    },
                    {
                        "key": "m1l3e4",
                        "tipo": "FILL_SQL",
                        "dif": 2,
                        "enunciado": (
                            "Completa la cláusula que ordena los resultados de una "
                            "consulta."
                        ),
                        "fragmento": "SELECT * FROM modulos ___ orden;",
                        "tiempo": 30,
                        "explicacion": (
                            "ORDER BY ordena el resultado por una o más columnas, "
                            "de forma ascendente (ASC) o descendente (DESC)."
                        ),
                        "opciones": mc("ORDER BY", "WHERE", "GROUP BY", "HAVING"),
                    },
                    {
                        "key": "m1l3e5",
                        "tipo": "MULTIPLE_CHOICE",
                        "dif": 3,
                        "enunciado": (
                            "La tabla estudiantes tiene una columna aula_id que "
                            "referencia aulas.id. ¿Qué tipo de clave es aula_id?"
                        ),
                        "fragmento": None,
                        "tiempo": 35,
                        "explicacion": (
                            "Una clave foránea referencia la clave primaria de "
                            "otra tabla y garantiza la integridad referencial entre "
                            "ambas."
                        ),
                        "opciones": mc(
                            "Clave foránea (FK).",
                            "Clave primaria (PK).",
                            "Clave candidata.",
                            "Superclave.",
                        ),
                    },
                ],
            },
        ],
    },
    {
        "id": 2,
        "materia_id": 1,
        "titulo": "Modelo Entidad-Relación (E-R)",
        "descripcion": (
            "Entidades, atributos, relaciones, claves y cardinalidades del "
            "modelo conceptual."
        ),
        "orden": 2,
        "icono": "account_tree",
        "lessons": [
            {
                "id": 4,
                "titulo": "Entidades, atributos y relaciones",
                "resumen": (
                    "Una entidad es un objeto del dominio; sus atributos la "
                    "describen y las relaciones la conectan con otras entidades."
                ),
                "orden": 1,
                "xp": 20,
                "exercises": [
                    {
                        "key": "m2l1e1",
                        "tipo": "MULTIPLE_CHOICE",
                        "dif": 1,
                        "enunciado": "¿Qué es una entidad en el modelo E-R?",
                        "fragmento": None,
                        "tiempo": 25,
                        "explicacion": (
                            "Una entidad representa un objeto o concepto del "
                            "dominio (estudiante, materia, préstamo) que tiene "
                            "existencia propia y se describe con atributos."
                        ),
                        "opciones": mc(
                            "Un objeto o concepto del dominio con existencia propia.",
                            "Una consulta SQL.",
                            "Una restricción de integridad.",
                            "Un índice de búsqueda.",
                        ),
                    },
                    {
                        "key": "m2l1e2",
                        "tipo": "TRUE_FALSE",
                        "dif": 1,
                        "enunciado": (
                            "Una relación en el modelo E-R asocia entidades entre "
                            "sí."
                        ),
                        "fragmento": None,
                        "tiempo": 20,
                        "explicacion": (
                            "Las relaciones describen cómo se vinculan las "
                            "entidades: un estudiante se inscribe en una materia, "
                            "un cliente realiza un pedido, etc."
                        ),
                        "opciones": tf(True),
                    },
                    {
                        "key": "m2l1e3",
                        "tipo": "MULTIPLE_CHOICE",
                        "dif": 2,
                        "enunciado": "¿Qué es un atributo?",
                        "fragmento": None,
                        "tiempo": 30,
                        "explicacion": (
                            "Un atributo es una propiedad o característica de una "
                            "entidad o relación, como el nombre o la fecha de "
                            "nacimiento de un estudiante."
                        ),
                        "opciones": mc(
                            "Una propiedad o característica de una entidad.",
                            "Una tabla completa.",
                            "Una consulta con JOIN.",
                            "Un usuario del sistema.",
                        ),
                    },
                    {
                        "key": "m2l1e4",
                        "tipo": "MULTIPLE_CHOICE",
                        "dif": 2,
                        "enunciado": "¿Cuál es un ejemplo de atributo multivaluado?",
                        "fragmento": None,
                        "tiempo": 30,
                        "explicacion": (
                            "Un atributo multivaluado puede tener varios valores "
                            "para una misma entidad, como los teléfonos de un "
                            "estudiante. En el modelo relacional se separa en otra "
                            "tabla para cumplir 1FN."
                        ),
                        "opciones": mc(
                            "Los teléfonos de un estudiante.",
                            "El número de cédula de un estudiante.",
                            "La fecha de nacimiento.",
                            "El nombre de una materia.",
                        ),
                    },
                    {
                        "key": "m2l1e5",
                        "tipo": "FILL_SQL",
                        "dif": 3,
                        "enunciado": (
                            "En el modelo relacional, una entidad se transforma en "
                            "una ___."
                        ),
                        "fragmento": None,
                        "tiempo": 30,
                        "explicacion": (
                            "Cada entidad del modelo conceptual se convierte en una "
                            "tabla; sus atributos se convierten en columnas y sus "
                            "instancias en filas."
                        ),
                        "opciones": mc("tabla", "consulta", "vista", "transacción"),
                    },
                ],
            },
            {
                "id": 5,
                "titulo": "Claves y cardinalidades",
                "resumen": (
                    "La clave primaria identifica cada fila. Las claves foráneas "
                    "conectan tablas y las cardinalidades describen cuántas "
                    "instancias participan en una relación."
                ),
                "orden": 2,
                "xp": 25,
                "exercises": [
                    {
                        "key": "m2l2e1",
                        "tipo": "MULTIPLE_CHOICE",
                        "dif": 1,
                        "enunciado": "¿Qué es una clave primaria?",
                        "fragmento": None,
                        "tiempo": 25,
                        "explicacion": (
                            "La clave primaria es el atributo o conjunto de "
                            "atributos que identifica de forma única cada fila de "
                            "una tabla."
                        ),
                        "opciones": mc(
                            "Un atributo o conjunto de atributos que identifica de forma única cada fila.",
                            "Una columna que puede repetirse sin problema.",
                            "Un índice que acelera las consultas.",
                            "Una consulta que devuelve todas las filas.",
                        ),
                    },
                    {
                        "key": "m2l2e2",
                        "tipo": "TRUE_FALSE",
                        "dif": 1,
                        "enunciado": (
                            "Una tabla puede tener varias claves candidatas, pero "
                            "una sola clave primaria."
                        ),
                        "fragmento": None,
                        "tiempo": 20,
                        "explicacion": (
                            "Pueden existir varias claves candidatas (columnas o "
                            "combinaciones únicas), pero se elige una como clave "
                            "primaria."
                        ),
                        "opciones": tf(True),
                    },
                    {
                        "key": "m2l2e3",
                        "tipo": "MULTIPLE_CHOICE",
                        "dif": 2,
                        "enunciado": "¿Qué significa una cardinalidad 1:N?",
                        "fragmento": None,
                        "tiempo": 30,
                        "explicacion": (
                            "En una relación 1:N, una fila de la entidad A se "
                            "relaciona con muchas filas de B, pero cada fila de B "
                            "se relaciona con una sola fila de A."
                        ),
                        "opciones": mc(
                            "Una fila de A se relaciona con muchas de B, pero cada B con una sola A.",
                            "Muchas filas de A se relacionan con muchas de B.",
                            "Una fila de A se relaciona con una sola de B.",
                            "No existe relación entre A y B.",
                        ),
                    },
                    {
                        "key": "m2l2e4",
                        "tipo": "MULTIPLE_CHOICE",
                        "dif": 2,
                        "enunciado": (
                            "¿Cómo se resuelve una relación N:M en el modelo "
                            "relacional?"
                        ),
                        "fragmento": None,
                        "tiempo": 30,
                        "explicacion": (
                            "Una relación N:M se transforma en una tabla "
                            "intermedia (tabla puente) que contiene las claves de "
                            "ambas entidades."
                        ),
                        "opciones": mc(
                            "Con una tabla intermedia con las claves de ambas entidades.",
                            "Duplicando la tabla A.",
                            "Eliminando una de las entidades.",
                            "Agregando una columna de texto con todos los valores.",
                        ),
                    },
                    {
                        "key": "m2l2e5",
                        "tipo": "FILL_SQL",
                        "dif": 3,
                        "enunciado": (
                            "La clave que referencia la clave primaria de otra "
                            "tabla se llama clave ___."
                        ),
                        "fragmento": None,
                        "tiempo": 30,
                        "explicacion": (
                            "La clave foránea (FK) referencia la clave primaria de "
                            "otra tabla y garantiza la integridad referencial."
                        ),
                        "opciones": mc(
                            "foránea",
                            "primaria",
                            "candidata",
                            "superclave",
                        ),
                    },
                ],
            },
        ],
    },
    {
        "id": 3,
        "materia_id": 1,
        "titulo": "Normalización Relacional",
        "descripcion": (
            "Primera, segunda y tercera forma normal para eliminar "
            "redundancias y anomalías."
        ),
        "orden": 3,
        "icono": "schema",
        "lessons": [
            {
                "id": 6,
                "titulo": "1FN y 2FN",
                "resumen": (
                    "1FN exige valores atómicos; 2FN elimina dependencias "
                    "parciales cuando la clave es compuesta."
                ),
                "orden": 1,
                "xp": 25,
                "exercises": [
                    {
                        "key": "m3l1e1",
                        "tipo": "MULTIPLE_CHOICE",
                        "dif": 2,
                        "enunciado": "¿Qué exige la Primera Forma Normal (1FN)?",
                        "fragmento": None,
                        "tiempo": 30,
                        "explicacion": (
                            "1FN exige que cada columna contenga un valor atómico "
                            "y que no existan grupos repetitivos."
                        ),
                        "opciones": mc(
                            "Valores atómicos y ausencia de grupos repetitivos.",
                            "Que todas las claves sean compuestas.",
                            "Que no existan claves foráneas.",
                            "Que la tabla tenga más de una clave primaria.",
                        ),
                    },
                    {
                        "key": "m3l1e2",
                        "tipo": "TRUE_FALSE",
                        "dif": 2,
                        "enunciado": (
                            "Guardar varios teléfonos en una sola columna separados "
                            "por comas cumple 1FN."
                        ),
                        "fragmento": None,
                        "tiempo": 25,
                        "explicacion": (
                            "No cumple 1FN: la columna contiene múltiples valores. "
                            "Se debe crear una tabla de teléfonos relacionada."
                        ),
                        "opciones": tf(False),
                    },
                    {
                        "key": "m3l1e3",
                        "tipo": "MULTIPLE_CHOICE",
                        "dif": 3,
                        "enunciado": "¿Qué es una dependencia parcial?",
                        "fragmento": None,
                        "tiempo": 35,
                        "explicacion": (
                            "Una dependencia parcial ocurre cuando un atributo no "
                            "clave depende solo de una parte de una clave primaria "
                            "compuesta."
                        ),
                        "opciones": mc(
                            "Un atributo no clave depende solo de parte de una clave compuesta.",
                            "Un atributo no clave depende de otro atributo no clave.",
                            "Una fila depende de otra fila.",
                            "Una tabla depende de otra tabla.",
                        ),
                    },
                    {
                        "key": "m3l1e4",
                        "tipo": "MULTIPLE_CHOICE",
                        "dif": 3,
                        "enunciado": (
                            "Una tabla con PK compuesta (pedido_id, producto_id) y "
                            "el atributo nombre_producto que depende solo de "
                            "producto_id viola..."
                        ),
                        "fragmento": None,
                        "tiempo": 35,
                        "explicacion": (
                            "nombre_producto depende solo de parte de la clave "
                            "compuesta, así que hay una dependencia parcial y se "
                            "viola 2FN."
                        ),
                        "opciones": mc("2FN", "1FN", "3FN", "Ninguna forma normal"),
                    },
                    {
                        "key": "m3l1e5",
                        "tipo": "FILL_SQL",
                        "dif": 3,
                        "enunciado": (
                            "Para eliminar un grupo repetitivo se crea una nueva "
                            "___."
                        ),
                        "fragmento": None,
                        "tiempo": 30,
                        "explicacion": (
                            "Los grupos repetitivos se eliminan separando los "
                            "valores en una nueva tabla relacionada."
                        ),
                        "opciones": mc("tabla", "columna", "vista", "restricción"),
                    },
                ],
            },
            {
                "id": 7,
                "titulo": "3FN y dependencias transitivas",
                "resumen": (
                    "3FN elimina dependencias transitivas: ningún atributo no "
                    "clave debe depender de otro atributo no clave."
                ),
                "orden": 2,
                "xp": 30,
                "exercises": [
                    {
                        "key": "m3l2e1",
                        "tipo": "MULTIPLE_CHOICE",
                        "dif": 3,
                        "enunciado": "¿Qué elimina la Tercera Forma Normal (3FN)?",
                        "fragmento": None,
                        "tiempo": 35,
                        "explicacion": (
                            "3FN elimina las dependencias transitivas entre "
                            "atributos no clave."
                        ),
                        "opciones": mc(
                            "Las dependencias transitivas entre atributos no clave.",
                            "Los valores atómicos.",
                            "Las claves foráneas.",
                            "Las tablas puente.",
                        ),
                    },
                    {
                        "key": "m3l2e2",
                        "tipo": "TRUE_FALSE",
                        "dif": 3,
                        "enunciado": (
                            "Una dependencia transitiva ocurre cuando un atributo "
                            "no clave depende de otro atributo no clave."
                        ),
                        "fragmento": None,
                        "tiempo": 30,
                        "explicacion": (
                            "Sí: si A → B y B → C, donde A es la clave y B no lo "
                            "es, entonces C depende transitivamente de A."
                        ),
                        "opciones": tf(True),
                    },
                    {
                        "key": "m3l2e3",
                        "tipo": "MULTIPLE_CHOICE",
                        "dif": 4,
                        "enunciado": (
                            "En empleado(id, nombre, depto_id, depto_nombre), "
                            "¿qué dependencia viola 3FN?"
                        ),
                        "fragmento": None,
                        "tiempo": 40,
                        "explicacion": (
                            "depto_nombre depende de depto_id, que no es clave; "
                            "depto_nombre depende transitivamente de id. Se separa "
                            "en una tabla departamentos."
                        ),
                        "opciones": mc(
                            "depto_nombre depende de depto_id, que no es clave.",
                            "nombre depende de id.",
                            "id es la clave primaria.",
                            "depto_id es una clave foránea.",
                        ),
                    },
                    {
                        "key": "m3l2e4",
                        "tipo": "MULTIPLE_CHOICE",
                        "dif": 4,
                        "enunciado": (
                            "¿Qué forma normal se alcanza después de eliminar las "
                            "dependencias transitivas?"
                        ),
                        "fragmento": None,
                        "tiempo": 35,
                        "explicacion": (
                            "Después de 1FN y 2FN, eliminar dependencias "
                            "transitivas lleva a 3FN."
                        ),
                        "opciones": mc("3FN", "1FN", "2FN", "4FN"),
                    },
                    {
                        "key": "m3l2e5",
                        "tipo": "ORDER_QUERY",
                        "dif": 4,
                        "enunciado": "Ordena el proceso de normalización.",
                        "fragmento": None,
                        "tiempo": 40,
                        "explicacion": (
                            "El orden es 1FN (atomicidad), 2FN (dependencias "
                            "parciales) y 3FN (dependencias transitivas)."
                        ),
                        "opciones": order_blocks(
                            "1. Eliminar grupos repetitivos (1FN)",
                            "2. Eliminar dependencias parciales (2FN)",
                            "3. Eliminar dependencias transitivas (3FN)",
                        ),
                    },
                ],
            },
        ],
    },
    {
        "id": 4,
        "materia_id": 1,
        "titulo": "SQL Esencial (DDL y DML)",
        "descripcion": (
            "CREATE TABLE, INSERT, UPDATE, DELETE y consultas SELECT con WHERE."
        ),
        "orden": 4,
        "icono": "code",
        "lessons": [
            {
                "id": 8,
                "titulo": "DDL y DML básico",
                "resumen": (
                    "DDL define estructuras (CREATE/ALTER/DROP); DML manipula "
                    "datos (INSERT/UPDATE/DELETE/SELECT)."
                ),
                "orden": 1,
                "xp": 20,
                "exercises": [
                    {
                        "key": "m4l1e1",
                        "tipo": "MULTIPLE_CHOICE",
                        "dif": 1,
                        "enunciado": "¿Qué sentencia crea una tabla?",
                        "fragmento": None,
                        "tiempo": 20,
                        "explicacion": (
                            "CREATE TABLE define una nueva tabla con sus columnas, "
                            "tipos y restricciones."
                        ),
                        "opciones": mc(
                            "CREATE TABLE",
                            "SELECT",
                            "UPDATE",
                            "DELETE",
                        ),
                    },
                    {
                        "key": "m4l1e2",
                        "tipo": "TRUE_FALSE",
                        "dif": 1,
                        "enunciado": "INSERT INTO agrega nuevas filas a una tabla.",
                        "fragmento": None,
                        "tiempo": 20,
                        "explicacion": (
                            "INSERT INTO inserta una o varias filas nuevas en una "
                            "tabla."
                        ),
                        "opciones": tf(True),
                    },
                    {
                        "key": "m4l1e3",
                        "tipo": "MULTIPLE_CHOICE",
                        "dif": 2,
                        "enunciado": "¿Qué sentencia modifica filas existentes?",
                        "fragmento": None,
                        "tiempo": 25,
                        "explicacion": (
                            "UPDATE modifica los valores de las filas que cumplen "
                            "una condición."
                        ),
                        "opciones": mc("UPDATE", "INSERT", "DELETE", "CREATE"),
                    },
                    {
                        "key": "m4l1e4",
                        "tipo": "MULTIPLE_CHOICE",
                        "dif": 2,
                        "enunciado": "¿Qué sentencia elimina filas?",
                        "fragmento": None,
                        "tiempo": 25,
                        "explicacion": (
                            "DELETE elimina filas. DROP elimina la tabla completa, "
                            "que es otra operación."
                        ),
                        "opciones": mc("DELETE", "SELECT", "ALTER", "CREATE"),
                    },
                    {
                        "key": "m4l1e5",
                        "tipo": "FILL_SQL",
                        "dif": 2,
                        "enunciado": (
                            "Completa la restricción que define la clave primaria."
                        ),
                        "fragmento": (
                            "CREATE TABLE estudiantes (id INT ___ KEY, "
                            "nombre VARCHAR(100));"
                        ),
                        "tiempo": 30,
                        "explicacion": (
                            "PRIMARY KEY declara la columna como clave primaria de "
                            "la tabla."
                        ),
                        "opciones": mc(
                            "PRIMARY",
                            "FOREIGN",
                            "UNIQUE",
                            "CHECK",
                        ),
                    },
                ],
            },
            {
                "id": 9,
                "titulo": "SELECT y WHERE",
                "resumen": (
                    "SELECT recupera columnas; FROM indica la tabla; WHERE filtra "
                    "filas; ORDER BY ordena el resultado."
                ),
                "orden": 2,
                "xp": 25,
                "exercises": [
                    {
                        "key": "m4l2e1",
                        "tipo": "MULTIPLE_CHOICE",
                        "dif": 1,
                        "enunciado": "¿Qué hace SELECT?",
                        "fragmento": None,
                        "tiempo": 20,
                        "explicacion": (
                            "SELECT consulta y recupera datos de una o varias "
                            "tablas."
                        ),
                        "opciones": mc(
                            "Consulta y recupera datos.",
                            "Elimina una tabla.",
                            "Crea un índice.",
                            "Inicia una transacción.",
                        ),
                    },
                    {
                        "key": "m4l2e2",
                        "tipo": "TRUE_FALSE",
                        "dif": 1,
                        "enunciado": "WHERE filtra filas antes de agrupar.",
                        "fragmento": None,
                        "tiempo": 20,
                        "explicacion": (
                            "WHERE se aplica a las filas antes de GROUP BY; HAVING "
                            "se aplica a los grupos después."
                        ),
                        "opciones": tf(True),
                    },
                    {
                        "key": "m4l2e3",
                        "tipo": "MULTIPLE_CHOICE",
                        "dif": 2,
                        "enunciado": "¿Qué cláusula ordena el resultado?",
                        "fragmento": None,
                        "tiempo": 25,
                        "explicacion": (
                            "ORDER BY ordena el resultado por una o más columnas."
                        ),
                        "opciones": mc("ORDER BY", "WHERE", "GROUP BY", "HAVING"),
                    },
                    {
                        "key": "m4l2e4",
                        "tipo": "FILL_SQL",
                        "dif": 2,
                        "enunciado": (
                            "Completa para ordenar el resultado de forma "
                            "ascendente."
                        ),
                        "fragmento": "SELECT * FROM estudiantes ORDER BY nombre ___;",
                        "tiempo": 25,
                        "explicacion": (
                            "ASC ordena de forma ascendente; DESC, de forma "
                            "descendente."
                        ),
                        "opciones": mc("ASC", "DESC", "WHERE", "NULLS"),
                    },
                    {
                        "key": "m4l2e5",
                        "tipo": "ORDER_QUERY",
                        "dif": 3,
                        "enunciado": (
                            "Ordena la consulta que lista estudiantes con nivel "
                            "mayor a 3, ordenados por nombre."
                        ),
                        "fragmento": None,
                        "tiempo": 35,
                        "explicacion": (
                            "El orden de las cláusulas es SELECT, FROM, WHERE y "
                            "ORDER BY."
                        ),
                        "opciones": order_blocks(
                            "SELECT nombre",
                            "FROM estudiantes",
                            "WHERE nivel > 3",
                            "ORDER BY nombre;",
                        ),
                    },
                ],
            },
        ],
    },
    {
        "id": 5,
        "materia_id": 1,
        "titulo": "Consultas Avanzadas e Integridad",
        "descripcion": (
            "JOIN, GROUP BY, HAVING, transacciones ACID, índices y bloqueos."
        ),
        "orden": 5,
        "icono": "insights",
        "lessons": [
            {
                "id": 10,
                "titulo": "JOIN y agrupación",
                "resumen": (
                    "JOIN combina tablas; GROUP BY agrupa filas y HAVING filtra "
                    "grupos."
                ),
                "orden": 1,
                "xp": 30,
                "exercises": [
                    {
                        "key": "m5l1e1",
                        "tipo": "MULTIPLE_CHOICE",
                        "dif": 2,
                        "enunciado": "¿Qué devuelve un INNER JOIN?",
                        "fragmento": None,
                        "tiempo": 30,
                        "explicacion": (
                            "INNER JOIN devuelve solo las filas que tienen "
                            "coincidencia en ambas tablas."
                        ),
                        "opciones": mc(
                            "Solo las filas que tienen coincidencia en ambas tablas.",
                            "Todas las filas de la tabla izquierda.",
                            "Todas las filas de ambas tablas, coincidan o no.",
                            "Solo las filas sin coincidencia.",
                        ),
                    },
                    {
                        "key": "m5l1e2",
                        "tipo": "MULTIPLE_CHOICE",
                        "dif": 2,
                        "enunciado": "¿Qué devuelve un LEFT JOIN?",
                        "fragmento": None,
                        "tiempo": 30,
                        "explicacion": (
                            "LEFT JOIN devuelve todas las filas de la tabla "
                            "izquierda y las coincidencias de la derecha; si no "
                            "hay coincidencia, rellena con NULL."
                        ),
                        "opciones": mc(
                            "Todas las filas de la izquierda y las coincidencias de la derecha.",
                            "Solo las coincidencias.",
                            "Todas las filas de la derecha.",
                            "Solo las filas sin coincidencia.",
                        ),
                    },
                    {
                        "key": "m5l1e3",
                        "tipo": "MULTIPLE_CHOICE",
                        "dif": 3,
                        "enunciado": "¿Para qué sirve GROUP BY?",
                        "fragmento": None,
                        "tiempo": 35,
                        "explicacion": (
                            "GROUP BY agrupa filas que comparten valores para "
                            "calcular agregados como COUNT, SUM o AVG."
                        ),
                        "opciones": mc(
                            "Agrupar filas para calcular agregados por grupo.",
                            "Ordenar el resultado.",
                            "Filtrar filas antes de agrupar.",
                            "Crear una tabla nueva.",
                        ),
                    },
                    {
                        "key": "m5l1e4",
                        "tipo": "MULTIPLE_CHOICE",
                        "dif": 3,
                        "enunciado": "¿Cuál es la diferencia entre WHERE y HAVING?",
                        "fragmento": None,
                        "tiempo": 35,
                        "explicacion": (
                            "WHERE filtra filas antes de agrupar; HAVING filtra "
                            "grupos después de GROUP BY."
                        ),
                        "opciones": mc(
                            "WHERE filtra filas antes de agrupar; HAVING filtra grupos después.",
                            "WHERE filtra grupos; HAVING filtra filas.",
                            "Son sinónimos exactos.",
                            "HAVING solo funciona con ORDER BY.",
                        ),
                    },
                    {
                        "key": "m5l1e5",
                        "tipo": "ORDER_QUERY",
                        "dif": 4,
                        "enunciado": (
                            "Ordena la consulta que cuenta intentos por estudiante "
                            "y muestra los que tienen más de 5."
                        ),
                        "fragmento": None,
                        "tiempo": 40,
                        "explicacion": (
                            "Primero SELECT y FROM, luego JOIN, después GROUP BY y "
                            "finalmente HAVING."
                        ),
                        "opciones": order_blocks(
                            "SELECT e.nombre, COUNT(i.id)",
                            "FROM estudiantes e",
                            "JOIN intentos i ON i.usuario_id = e.id",
                            "GROUP BY e.nombre",
                            "HAVING COUNT(i.id) > 5;",
                        ),
                    },
                ],
            },
            {
                "id": 11,
                "titulo": "ACID, índices y bloqueos",
                "resumen": (
                    "ACID protege las transacciones; los índices aceleran "
                    "consultas; los bloqueos y el aislamiento manejan la "
                    "concurrencia."
                ),
                "orden": 2,
                "xp": 35,
                "exercises": [
                    {
                        "key": "m5l2e1",
                        "tipo": "MULTIPLE_CHOICE",
                        "dif": 2,
                        "enunciado": "¿Qué significa ACID?",
                        "fragmento": None,
                        "tiempo": 30,
                        "explicacion": (
                            "ACID: Atomicidad, Consistencia, Aislamiento y "
                            "Durabilidad."
                        ),
                        "opciones": mc(
                            "Atomicidad, Consistencia, Aislamiento y Durabilidad.",
                            "Almacenamiento, Consulta, Índice y Datos.",
                            "Autenticación, Control, Integridad y Disponibilidad.",
                            "Agregación, Cifrado, Indexación y Depuración.",
                        ),
                    },
                    {
                        "key": "m5l2e2",
                        "tipo": "TRUE_FALSE",
                        "dif": 2,
                        "enunciado": (
                            "La atomicidad garantiza que una transacción se aplica "
                            "completa o no se aplica."
                        ),
                        "fragmento": None,
                        "tiempo": 25,
                        "explicacion": (
                            "La atomicidad es todo o nada: si una parte falla, se "
                            "revierte toda la transacción."
                        ),
                        "opciones": tf(True),
                    },
                    {
                        "key": "m5l2e3",
                        "tipo": "MULTIPLE_CHOICE",
                        "dif": 3,
                        "enunciado": "¿Cuál es el propósito principal de un índice?",
                        "fragmento": None,
                        "tiempo": 35,
                        "explicacion": (
                            "Un índice acelera las búsquedas a costa de espacio y "
                            "de un poco de trabajo extra en las escrituras."
                        ),
                        "opciones": mc(
                            "Acelerar búsquedas a costa de espacio y escritura.",
                            "Garantizar la atomicidad.",
                            "Eliminar las claves foráneas.",
                            "Cifrar los datos.",
                        ),
                    },
                    {
                        "key": "m5l2e4",
                        "tipo": "MULTIPLE_CHOICE",
                        "dif": 3,
                        "enunciado": (
                            "¿Qué problema describe una lectura fantasma "
                            "(phantom read)?"
                        ),
                        "fragmento": None,
                        "tiempo": 35,
                        "explicacion": (
                            "Una lectura fantasma ocurre cuando una transacción ve "
                            "filas nuevas insertadas por otra transacción que "
                            "cumplen su condición."
                        ),
                        "opciones": mc(
                            "Una transacción ve filas nuevas que otra insertó y que cumplen su condición.",
                            "Dos transacciones leen el mismo dato sin problemas.",
                            "Una transacción se ejecuta dos veces.",
                            "Un índice se corrompe.",
                        ),
                    },
                    {
                        "key": "m5l2e5",
                        "tipo": "MULTIPLE_CHOICE",
                        "dif": 4,
                        "enunciado": "¿Qué es un deadlock?",
                        "fragmento": None,
                        "tiempo": 40,
                        "explicacion": (
                            "Un deadlock ocurre cuando dos o más transacciones se "
                            "bloquean mutuamente esperando recursos que la otra "
                            "retiene."
                        ),
                        "opciones": mc(
                            "Dos transacciones se bloquean mutuamente esperando recursos.",
                            "Una consulta sin índices.",
                            "Una tabla sin clave primaria.",
                            "Un respaldo incompleto.",
                        ),
                    },
                ],
            },
        ],
    },
    {
        "id": 6,
        "materia_id": 2,
        "titulo": "Fundamentos de Programación",
        "descripcion": (
            "Variables, tipos de datos, condicionales y bucles."
        ),
        "orden": 1,
        "icono": "terminal",
        "lessons": [
            {
                "id": 12,
                "titulo": "Variables y tipos de datos",
                "resumen": (
                    "Una variable almacena un valor; los tipos definen qué clase "
                    "de valor puede contener."
                ),
                "orden": 1,
                "xp": 20,
                "exercises": [
                    {
                        "key": "p1l1e1",
                        "tipo": "MULTIPLE_CHOICE",
                        "dif": 1,
                        "enunciado": "¿Qué es una variable?",
                        "fragmento": None,
                        "tiempo": 20,
                        "explicacion": (
                            "Una variable es un espacio con nombre que almacena un "
                            "valor que puede cambiar durante la ejecución."
                        ),
                        "opciones": mc(
                            "Un espacio con nombre que almacena un valor que puede cambiar.",
                            "Una función que no recibe parámetros.",
                            "Un archivo de texto.",
                            "Una base de datos completa.",
                        ),
                    },
                    {
                        "key": "p1l1e2",
                        "tipo": "TRUE_FALSE",
                        "dif": 1,
                        "enunciado": (
                            "Un tipo de dato entero almacena números sin "
                            "decimales."
                        ),
                        "fragmento": None,
                        "tiempo": 20,
                        "explicacion": (
                            "Los enteros (int) almacenan números sin parte "
                            "decimal; los flotantes manejan decimales."
                        ),
                        "opciones": tf(True),
                    },
                    {
                        "key": "p1l1e3",
                        "tipo": "MULTIPLE_CHOICE",
                        "dif": 2,
                        "enunciado": "¿Qué tipo usarías para un nombre?",
                        "fragmento": None,
                        "tiempo": 25,
                        "explicacion": (
                            "Un nombre es texto, por lo que se usa una cadena de "
                            "texto (string)."
                        ),
                        "opciones": mc(
                            "Cadena de texto (string).",
                            "Entero (int).",
                            "Booleano (bool).",
                            "Flotante (float).",
                        ),
                    },
                    {
                        "key": "p1l1e4",
                        "tipo": "MULTIPLE_CHOICE",
                        "dif": 2,
                        "enunciado": "¿Qué tipo representa verdadero/falso?",
                        "fragmento": None,
                        "tiempo": 25,
                        "explicacion": (
                            "El tipo booleano solo tiene dos valores: verdadero o "
                            "falso."
                        ),
                        "opciones": mc("Booleano", "Entero", "Cadena", "Flotante"),
                    },
                    {
                        "key": "p1l1e5",
                        "tipo": "FILL_SQL",
                        "dif": 2,
                        "enunciado": (
                            "Completa: una variable debe ___ antes de usarse."
                        ),
                        "fragmento": None,
                        "tiempo": 25,
                        "explicacion": (
                            "En la mayoría de los lenguajes, una variable debe "
                            "declararse antes de usarse."
                        ),
                        "opciones": mc(
                            "declararse",
                            "borrarse",
                            "compilarse",
                            "imprimirse",
                        ),
                    },
                ],
            },
            {
                "id": 13,
                "titulo": "Condicionales y bucles",
                "resumen": (
                    "if/else toma decisiones; for y while repiten bloques."
                ),
                "orden": 2,
                "xp": 25,
                "exercises": [
                    {
                        "key": "p1l2e1",
                        "tipo": "MULTIPLE_CHOICE",
                        "dif": 1,
                        "enunciado": (
                            "¿Qué estructura ejecuta código solo si se cumple una "
                            "condición?"
                        ),
                        "fragmento": None,
                        "tiempo": 20,
                        "explicacion": (
                            "La estructura if evalúa una condición y ejecuta su "
                            "bloque solo si es verdadera."
                        ),
                        "opciones": mc("if", "for", "while", "print"),
                    },
                    {
                        "key": "p1l2e2",
                        "tipo": "TRUE_FALSE",
                        "dif": 1,
                        "enunciado": (
                            "Un bucle while se repite mientras la condición sea "
                            "verdadera."
                        ),
                        "fragmento": None,
                        "tiempo": 20,
                        "explicacion": (
                            "while repite el bloque mientras la condición se "
                            "evalúe como verdadera."
                        ),
                        "opciones": tf(True),
                    },
                    {
                        "key": "p1l2e3",
                        "tipo": "MULTIPLE_CHOICE",
                        "dif": 2,
                        "enunciado": "¿Para qué sirve un bucle for?",
                        "fragmento": None,
                        "tiempo": 25,
                        "explicacion": (
                            "for se usa para repetir un bloque un número conocido "
                            "de veces o para recorrer una colección."
                        ),
                        "opciones": mc(
                            "Repetir un bloque un número conocido de veces o recorrer una colección.",
                            "Declarar una variable.",
                            "Definir una función.",
                            "Cerrar el programa.",
                        ),
                    },
                    {
                        "key": "p1l2e4",
                        "tipo": "MULTIPLE_CHOICE",
                        "dif": 2,
                        "enunciado": (
                            "¿Qué bloque se ejecuta si la condición del if es "
                            "falsa?"
                        ),
                        "fragmento": None,
                        "tiempo": 25,
                        "explicacion": (
                            "El bloque else se ejecuta cuando la condición del if "
                            "es falsa."
                        ),
                        "opciones": mc("else", "for", "while", "return"),
                    },
                    {
                        "key": "p1l2e5",
                        "tipo": "ORDER_QUERY",
                        "dif": 3,
                        "enunciado": "Ordena el condicional.",
                        "fragmento": None,
                        "tiempo": 35,
                        "explicacion": (
                            "Primero el if con su bloque, luego else con el suyo y "
                            "al final la llave de cierre."
                        ),
                        "opciones": order_blocks(
                            "if (edad >= 18) {",
                            'print("Mayor de edad");',
                            "} else {",
                            'print("Menor de edad");',
                            "}",
                        ),
                    },
                ],
            },
        ],
    },
]


# ---------------------------------------------------------------------------
# Intentos de demostración
# (estudiante, clave de ejercicio, correcto, ms, días_atrás, minuto, contexto)
# ---------------------------------------------------------------------------
ATTEMPTS = [
    # Carlos: avanza por SABD y tiene fallos puntuales en normalización.
    (3, "m1l1e1", True, 18000, 10, 0, "LECCION"),
    (3, "m1l1e2", True, 22000, 10, 1, "LECCION"),
    (3, "m1l1e3", True, 26000, 10, 2, "LECCION"),
    (3, "m1l1e4", True, 31000, 10, 3, "LECCION"),
    (3, "m1l1e5", True, 28000, 10, 4, "LECCION"),
    (3, "m1l2e1", True, 15000, 9, 0, "LECCION"),
    (3, "m1l2e2", True, 18000, 9, 1, "LECCION"),
    (3, "m1l2e3", True, 27000, 9, 2, "LECCION"),
    (3, "m1l2e4", True, 29000, 9, 3, "LECCION"),
    (3, "m1l2e5", True, 32000, 9, 4, "LECCION"),
    (3, "m1l3e1", True, 20000, 8, 0, "LECCION"),
    (3, "m1l3e2", True, 19000, 8, 1, "LECCION"),
    (3, "m1l3e3", False, 41000, 8, 2, "LECCION"),
    (3, "m1l3e3", True, 33000, 8, 3, "LECCION"),
    (3, "m1l3e4", False, 38000, 8, 4, "LECCION"),
    (3, "m1l3e4", True, 31000, 8, 5, "LECCION"),
    (3, "m1l3e5", True, 30000, 8, 6, "LECCION"),
    (3, "m2l1e1", True, 22000, 6, 0, "LECCION"),
    (3, "m2l1e2", True, 18000, 6, 1, "LECCION"),
    (3, "m2l1e3", True, 26000, 6, 2, "LECCION"),
    (3, "m2l2e1", True, 21000, 6, 3, "LECCION"),
    (3, "m2l2e2", True, 17000, 6, 4, "LECCION"),
    (3, "m2l2e3", True, 29000, 6, 5, "LECCION"),
    (3, "m3l1e1", True, 28000, 5, 0, "LECCION"),
    (3, "m3l1e2", True, 24000, 5, 1, "LECCION"),
    (3, "m3l1e3", True, 34000, 5, 2, "LECCION"),
    (3, "m3l2e1", False, 42000, 3, 0, "LECCION"),
    (3, "m3l2e1", True, 35000, 3, 1, "LECCION"),
    (3, "m3l2e2", False, 39000, 3, 2, "LECCION"),
    (3, "m3l2e2", True, 32000, 3, 3, "LECCION"),
    (3, "m3l2e3", False, 45000, 3, 4, "LECCION"),
    (3, "m3l2e3", True, 38000, 3, 5, "LECCION"),
    (3, "m4l1e1", True, 14000, 2, 0, "LECCION"),
    (3, "m4l1e2", True, 18000, 2, 1, "LECCION"),
    (3, "m4l1e3", True, 24000, 2, 2, "LECCION"),
    (3, "m4l2e1", True, 16000, 2, 3, "LECCION"),
    (3, "m4l2e2", True, 19000, 2, 4, "LECCION"),
    (3, "m5l1e1", True, 28000, 1, 0, "LECCION"),
    (3, "m5l1e2", False, 40000, 1, 1, "LECCION"),
    (3, "m5l1e2", True, 33000, 1, 2, "LECCION"),
    (3, "m5l1e3", True, 36000, 1, 3, "LECCION"),
    # Programación: Carlos también está inscrito.
    (3, "p1l1e1", True, 18000, 4, 0, "LECCION"),
    (3, "p1l1e2", True, 16000, 4, 1, "LECCION"),
    (3, "p1l1e3", True, 22000, 4, 2, "LECCION"),

    # Ana: necesita repaso en JOIN/GROUP BY y 3FN.
    (4, "m1l1e1", True, 24000, 7, 0, "LECCION"),
    (4, "m1l1e2", True, 28000, 7, 1, "LECCION"),
    (4, "m1l1e3", False, 43000, 7, 2, "LECCION"),
    (4, "m3l1e1", True, 36000, 5, 0, "LECCION"),
    (4, "m3l1e2", True, 31000, 5, 1, "LECCION"),
    (4, "m3l2e1", False, 47000, 4, 0, "LECCION"),
    (4, "m3l2e1", False, 49000, 4, 1, "LECCION"),
    (4, "m3l2e2", False, 44000, 4, 2, "LECCION"),
    (4, "m5l1e1", False, 45000, 3, 0, "LECCION"),
    (4, "m5l1e2", True, 39000, 3, 1, "LECCION"),
    (4, "m5l1e3", False, 52000, 3, 2, "LECCION"),
    (4, "m5l1e4", False, 50000, 2, 0, "LECCION"),
    (4, "m5l1e1", False, 48000, 2, 1, "LECCION"),
    (4, "m5l1e3", False, 54000, 2, 2, "LECCION"),
    (4, "m5l1e4", False, 51000, 1, 0, "LECCION"),
    (4, "m5l1e1", False, 46000, 1, 1, "REPASO"),
    (4, "m5l1e3", False, 53000, 1, 2, "REPASO"),
]


def sql_str(value: str | None) -> str:
    if value is None:
        return "NULL"
    return "'" + value.replace("'", "''") + "'"


def build() -> str:
    lines: list[str] = []
    add = lines.append

    add("-- ============================================================================")
    add("-- PROYECTO: Solzen — Tutor Inteligente de Micro-Aprendizaje Adaptativo")
    add("-- ARCHIVO : 03_seed.sql")
    add("-- GENERADO: tools/content/generate_seed.py")
    add("-- OBJETIVO: Datos demo de SABD + Fundamentos de Programación.")
    add("-- REQUIERE: 01_schema.sql y 04_triggers.sql")
    add("-- ============================================================================")
    add("")
    add("BEGIN;")
    add("")

    add("-- 1. ROLES ---------------------------------------------------------------")
    add("INSERT INTO roles (id, nombre) OVERRIDING SYSTEM VALUE VALUES")
    add("    (1, 'ESTUDIANTE'),")
    add("    (2, 'DOCENTE'),")
    add("    (3, 'ADMIN');")
    add("")

    add("-- 2. USUARIOS -------------------------------------------------------------")
    add("INSERT INTO usuarios")
    add("    (id, rol_id, nombre_completo, correo, password_hash, activo, creado_en)")
    add("OVERRIDING SYSTEM VALUE VALUES")
    add("    (1, 2, 'Prof. Edwin Flores', 'edwin.flores@solzen.local', NULL, TRUE, NOW() - INTERVAL '120 days'),")
    add("    (2, 2, 'Prof. Ana Torres', 'ana.torres@solzen.local', NULL, TRUE, NOW() - INTERVAL '100 days'),")
    add("    (3, 1, 'Carlos Pérez', 'carlos.perez@solzen.local', NULL, TRUE, NOW() - INTERVAL '90 days'),")
    add("    (4, 1, 'Ana Rodríguez', 'ana.rodriguez@solzen.local', NULL, TRUE, NOW() - INTERVAL '80 days'),")
    add("    (5, 1, 'María González', 'maria.gonzalez@solzen.local', NULL, TRUE, NOW() - INTERVAL '70 days');")
    add("")

    add("-- 3. INSIGNIAS -------------------------------------------------------------")
    add("INSERT INTO insignias (id, codigo, nombre, descripcion, icono)")
    add("OVERRIDING SYSTEM VALUE VALUES")
    add("    (1, 'PRIMER_PASO', 'Primer paso', 'Completa tu primera lección.', 'flag'),")
    add("    (2, 'RACHA_3', 'Constancia', 'Mantén una racha de 3 días consecutivos.', 'local_fire_department'),")
    add("    (3, 'EXPLORADOR_BD', 'Explorador de BD', 'Completa un módulo completo.', 'explore'),")
    add("    (4, 'MAESTRO_SQL', 'Maestro SQL', 'Completa el módulo de SQL Esencial.', 'code');")
    add("")

    add("-- 4. MATERIAS --------------------------------------------------------------")
    add("INSERT INTO materias")
    add("    (id, docente_id, nombre, descripcion, codigo_acceso, periodo_academico, icono, color, activa, creado_en)")
    add("OVERRIDING SYSTEM VALUE VALUES")
    add("    (1, 1, 'SABD — Sistemas Administradores de Bases de Datos',")
    add("     'Fundamentos, modelo E-R, normalización, SQL y consultas avanzadas.',")
    add("     'SABD-2026-D2', '2026-II', 'storage', '#5A5BD6', TRUE, NOW() - INTERVAL '40 days'),")
    add("    (2, 2, 'Fundamentos de Programación',")
    add("     'Variables, tipos de datos, condicionales y bucles.',")
    add("     'PROG-2026-I', '2026-II', 'terminal', '#19B394', TRUE, NOW() - INTERVAL '30 days');")
    add("")

    add("-- 5. INSCRIPCIONES ---------------------------------------------------------")
    add("INSERT INTO materia_estudiantes (materia_id, estudiante_id, fecha_inscripcion) VALUES")
    add("    (1, 3, NOW() - INTERVAL '28 days'),")
    add("    (1, 4, NOW() - INTERVAL '28 days'),")
    add("    (1, 5, NOW() - INTERVAL '28 days'),")
    add("    (2, 3, NOW() - INTERVAL '20 days');")
    add("")

    add("-- 6. MÓDULOS ---------------------------------------------------------------")
    add("INSERT INTO modulos (id, materia_id, titulo, descripcion, orden, icono, activo)")
    add("OVERRIDING SYSTEM VALUE VALUES")
    for index, module in enumerate(MODULES):
        suffix = ";" if index == len(MODULES) - 1 else ","
        add(
            f"    ({module['id']}, {module['materia_id']}, {sql_str(module['titulo'])}, "
            f"{sql_str(module['descripcion'])}, {module['orden']}, "
            f"{sql_str(module['icono'])}, TRUE){suffix}"
        )
    add("")

    add("-- 7. LECCIONES -------------------------------------------------------------")
    add("INSERT INTO lecciones")
    add("    (id, modulo_id, titulo, resumen_teorico, orden, xp_recompensa, activo)")
    add("OVERRIDING SYSTEM VALUE VALUES")
    lesson_rows = []
    for module in MODULES:
        for lesson in module["lessons"]:
            lesson_rows.append(
                f"    ({lesson['id']}, {module['id']}, {sql_str(lesson['titulo'])}, "
                f"{sql_str(lesson['resumen'])}, {lesson['orden']}, {lesson['xp']}, TRUE)"
            )
    for index, row in enumerate(lesson_rows):
        add(row + (";" if index == len(lesson_rows) - 1 else ","))
    add("")

    exercise_rows = []
    option_rows = []
    exercise_ids: dict[str, int] = {}
    next_exercise_id = 1
    next_option_id = 1

    for module in MODULES:
        for lesson in module["lessons"]:
            for exercise in lesson["exercises"]:
                exercise_id = next_exercise_id
                next_exercise_id += 1
                exercise_ids[exercise["key"]] = exercise_id
                exercise_rows.append(
                    f"    ({exercise_id}, {lesson['id']}, "
                    f"{sql_str(exercise['tipo'])}, {exercise['dif']}, "
                    f"{sql_str(exercise['enunciado'])}, "
                    f"{sql_str(exercise['fragmento'])}, {exercise['tiempo']}, "
                    f"{sql_str(exercise['explicacion'])}, TRUE)"
                )
                for option in exercise["opciones"]:
                    if len(option) == 2:
                        texto, correcta = option
                        orden = None
                    else:
                        texto, correcta, orden = option
                    option_rows.append(
                        f"    ({next_option_id}, {exercise_id}, "
                        f"{sql_str(texto)}, {'TRUE' if correcta else 'FALSE'}, "
                        f"{'NULL' if orden is None else orden})"
                    )
                    next_option_id += 1

    add("-- 8. EJERCICIOS ------------------------------------------------------------")
    add("INSERT INTO ejercicios")
    add("    (id, leccion_id, tipo_ejercicio, nivel_dificultad, enunciado,")
    add("     fragmento_codigo, tiempo_estimado_seg, explicacion_pedagogica, activo)")
    add("OVERRIDING SYSTEM VALUE VALUES")
    for index, row in enumerate(exercise_rows):
        add(row + (";" if index == len(exercise_rows) - 1 else ","))
    add("")

    add("-- 9. OPCIONES --------------------------------------------------------------")
    add("INSERT INTO opciones_ejercicio")
    add("    (id, ejercicio_id, texto_opcion, es_correcta, orden_correcto)")
    add("OVERRIDING SYSTEM VALUE VALUES")
    for index, row in enumerate(option_rows):
        add(row + (";" if index == len(option_rows) - 1 else ","))
    add("")

    add("-- 10. INTENTOS DE DEMOSTRACIÓN --------------------------------------------")
    add("INSERT INTO intentos_ejercicio")
    add("    (usuario_id, ejercicio_id, sesion_id, contexto, es_correcto,")
    add("     tiempo_respuesta_ms, dificultad_al_momento)")
    add("VALUES")
    sorted_attempts = sorted(ATTEMPTS, key=lambda item: (-item[4], item[5]))
    attempt_rows = []
    for student_id, key, correct, time_ms, days_ago, minute, contexto in sorted_attempts:
        session_id = uuid.uuid5(
            uuid.NAMESPACE_DNS, f"solzen-seed-{student_id}-{days_ago}"
        )
        attempt_rows.append(
            f"    ({student_id}, {exercise_ids[key]}, '{session_id}'::uuid, "
            f"'{contexto}', {'TRUE' if correct else 'FALSE'}, {time_ms}, 1)"
        )
    for index, row in enumerate(attempt_rows):
        add(row + (";" if index == len(attempt_rows) - 1 else ","))
    add("")

    add("-- 11. INSIGNIAS DEMO -------------------------------------------------------")
    add("INSERT INTO usuario_insignias (usuario_id, insignia_id, fecha_obtencion) VALUES")
    add("    (3, 1, NOW() - INTERVAL '10 days'),")
    add("    (3, 2, NOW() - INTERVAL '3 days')")
    add("ON CONFLICT (usuario_id, insignia_id) DO NOTHING;")
    add("")

    add("-- 12. SECUENCIAS -----------------------------------------------------------")
    for table, column in [
        ("roles", "id"),
        ("usuarios", "id"),
        ("materias", "id"),
        ("modulos", "id"),
        ("lecciones", "id"),
        ("ejercicios", "id"),
        ("opciones_ejercicio", "id"),
        ("intentos_ejercicio", "id"),
        ("insignias", "id"),
    ]:
        add(
            f"SELECT setval(pg_get_serial_sequence('{table}', '{column}'), "
            f"(SELECT COALESCE(MAX({column}), 1) FROM {table}), TRUE);"
        )
    add("")
    add("COMMIT;")
    add("")
    return "\n".join(lines)


if __name__ == "__main__":
    OUTPUT.write_text(build(), encoding="utf-8")
    print(f"Seed generado en {OUTPUT}")
