# Scripts SQL — cua-orq

Orden de ejecucion sobre una BD Postgres limpia:

```bash
psql $DATABASE_URL -f scripts/init.sql           # 1. schema (idempotente)
psql $DATABASE_URL -f scripts/seed-synthetic.sql # 2. datos demo
```

## Archivos

- **`init.sql`** — Schema completo (3 schemas, 6 enums, 20 tablas, 1 materialized view, 23 indices, 13 FKs). Idempotente via `IF NOT EXISTS`.
- **`seed-synthetic.sql`** — Datos sinteticos: 1 admin + 5 roles + 5 contrataciones en distintos estados FSM + 3 workflows representativos + catalogo de 8 cargos.

## Credenciales del seed

- `admin@clinicauandes.cl` / `admin123` — rol admin
- `cargo@clinicauandes.cl` / `admin123` — rol cargo

**Cambiar inmediatamente despues de la primera carga en cualquier ambiente que no sea local de prueba.**

## Validacion post-carga

```sql
SELECT count(*) FROM contratacion.contrataciones;                                -- 5
SELECT estado_actual, count(*) FROM contratacion.workflows GROUP BY 1;
SELECT email FROM usuarios.users;
SELECT estado_completo, count(*) FROM reportes.v_historico GROUP BY 1;
```

## Refrescar vista materializada

```sql
REFRESH MATERIALIZED VIEW CONCURRENTLY reportes.v_historico;
```
