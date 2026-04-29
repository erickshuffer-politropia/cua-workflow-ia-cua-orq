# cua-orq

Orquestador de workflow de contratacion para CUA (Clinica Universidad de los Andes). Implementa una FSM (XState) que coordina el flujo entre `srv-contratacion` y `adp-gateway` (BUK/SAP/AzureAD).

## Stack

- Node.js 22 + Express 4
- XState 5 (FSM)
- PostgreSQL via `pg`
- JWT auth + Helmet
- pino logging

## Flujo FSM

```
SAP:    CREADO -> VALIDANDO_CARGO -> CARGO_VALIDADO -> CREANDO_BP
        -> BP_CREADO -> VALIDANDO_EMAIL -> FINALIZADO
NoSAP:  CREADO -> VALIDANDO_EMAIL -> FINALIZADO
Fallback: cualquier estado -> INTERVENCION_MANUAL
```

## Correr local

```bash
npm install
cp .env.example .env
# Completar .env (al menos DATABASE_URL y JWT_SECRET)
psql $DATABASE_URL -f scripts/init.sql
node src/index.js
```

Health check: `GET http://localhost:3001/health`

## Deploy Heroku

Ver [docs/HANDOFF.md](docs/HANDOFF.md) para el flujo completo de deploy y variables de entorno.

## Servicios upstream/downstream

```
cua-page (Netlify) -> cua-orq -> srv-contratacion
                              -> adp-gateway (BUK/SAP/AzureAD)
                              -> Postgres
```

## Licencia

Propietario - Politropia / Clinica Universidad de los Andes.
