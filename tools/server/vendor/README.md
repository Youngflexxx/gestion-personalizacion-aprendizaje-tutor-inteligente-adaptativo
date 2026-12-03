# Binarios de PostgreSQL portable

El repo no versiona los binarios de PostgreSQL. Para desarrollo:

1. Descarga el ZIP oficial de **PostgreSQL 16 para Windows x64**.
2. Guárdalo como `pgsql16.zip` en esta carpeta.
3. Ejecuta `python ../run_server.py`; el launcher lo extrae en `../pgsql/`.

Para el entorno aislado, el ZIP de entrega `SolzenServer.zip` ya incluye
`pgsql/` completo, por lo que no hace falta descargar nada.
