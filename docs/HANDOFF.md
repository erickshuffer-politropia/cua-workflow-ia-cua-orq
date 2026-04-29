# Handoff a Heroku — cua-orq

Documento operativo para que el equipo de Politropia conecte este repo a Heroku.

## 1. Prerequisitos

- Cuenta Heroku con plan eco/basic activo
- Heroku CLI instalado (`brew install heroku/brew/heroku` o equivalente)
- Acceso lectura/colaborador a `github.com/erickshuffer-politropia/cua-workflow-ia-cua-orq`

## 2. Crear app en Heroku

```bash
heroku create cua-workflow-ia-cua-orq --stack container
heroku addons:create heroku-postgresql:essential-0 -a cua-workflow-ia-cua-orq
heroku stack:set container -a cua-workflow-ia-cua-orq
```

`DATABASE_URL` queda configurado automaticamente por el addon Postgres.

## 3. Variables de entorno (Config Vars)

Configurar en Heroku Dashboard > Settings > Config Vars, o via CLI:

```bash
heroku config:set NODE_ENV=production -a cua-workflow-ia-cua-orq
heroku config:set LOG_LEVEL=info -a cua-workflow-ia-cua-orq
heroku config:set DB_SSL=true -a cua-workflow-ia-cua-orq
heroku config:set JWT_SECRET="$(openssl rand -hex 32)" -a cua-workflow-ia-cua-orq
heroku config:set INTERNAL_SERVICE_SECRET="$(openssl rand -hex 32)" -a cua-workflow-ia-cua-orq
heroku config:set MOCK_MODE=true -a cua-workflow-ia-cua-orq
heroku config:set ALLOWED_ORIGINS="https://cua-workflow-ia-front.netlify.app" -a cua-workflow-ia-cua-orq
heroku config:set ADP_BUK_URL="https://cua-workflow-ia-adp-gateway.herokuapp.com" -a cua-workflow-ia-cua-orq
heroku config:set ADP_SAP_URL="https://cua-workflow-ia-adp-gateway.herokuapp.com" -a cua-workflow-ia-cua-orq
heroku config:set ADP_AZUREAD_URL="https://cua-workflow-ia-adp-gateway.herokuapp.com" -a cua-workflow-ia-cua-orq
heroku config:set SRV_CONTRATACION_URL="https://cua-workflow-ia-srv-contratacion.herokuapp.com" -a cua-workflow-ia-cua-orq
```

Notas:
- `JWT_SECRET` y `INTERNAL_SERVICE_SECRET` deben ser identicos a los de `srv-contratacion` para que la auth inter-servicio funcione.
- Las 3 URLs `ADP_BUK_URL`, `ADP_SAP_URL`, `ADP_AZUREAD_URL` apuntan al **mismo** servicio `adp-gateway` (es un adaptador unificado).
- `SRV_AIBO_URL` y `SRV_NOTIF_URL` se dejan sin setear — son fire-and-forget non-blocking.

| Variable | Requerido | Ejemplo | Nota |
|---|---|---|---|
| `DATABASE_URL` | si | (auto) | Heroku Postgres lo inyecta |
| `JWT_SECRET` | si | random hex 64 | mismo en orq y contratacion |
| `INTERNAL_SERVICE_SECRET` | si | random hex 64 | mismo en orq y contratacion |
| `ALLOWED_ORIGINS` | si | URL Netlify | comma-separated |
| `MOCK_MODE` | si | "true" demo / "false" real | |
| `ADP_BUK_URL` | si | URL adp-gateway | |
| `ADP_SAP_URL` | si | URL adp-gateway | misma de arriba |
| `ADP_AZUREAD_URL` | si | URL adp-gateway | misma de arriba |
| `SRV_CONTRATACION_URL` | si | URL Heroku contratacion | |
| `DB_SSL` | si | "true" | Heroku Postgres lo requiere |
| `NODE_ENV` | si | "production" | |
| `LOG_LEVEL` | no | "info" default | |
| `PORT` | no | (auto Heroku) | |
| `SRV_AIBO_URL` | no | (vacio) | fire-and-forget |
| `SRV_NOTIF_URL` | no | (vacio) | fire-and-forget |

## 4. Inicializar BD

Una vez creada la app y addon Postgres:

```bash
heroku pg:psql -a cua-workflow-ia-cua-orq < scripts/init.sql
```

El script crea schemas `contratacion`, `usuarios`, `reportes` con todas las tablas, indices, FKs, vista materializada y seed inicial.

## 5. Conectar el repo y deployar

```bash
heroku git:remote -a cua-workflow-ia-cua-orq
git push heroku main
```

Heroku detecta el `Dockerfile` (stack container) y construye automaticamente.

## 6. Validar deploy

```bash
heroku open -a cua-workflow-ia-cua-orq
# O directamente:
curl https://cua-workflow-ia-cua-orq.herokuapp.com/health
# Esperado: {"status":"ok","service":"cua-orq",...}
heroku logs --tail -a cua-workflow-ia-cua-orq
```

## 7. Conexion con cua-page (Netlify)

En la app Netlify del frontend, configurar:

```
CUA_ORQ_URL=https://cua-workflow-ia-cua-orq.herokuapp.com
```

## 8. Troubleshooting

| Sintoma | Causa probable | Fix |
|---|---|---|
| 502 al iniciar | `JWT_SECRET` no configurado | `heroku config:set JWT_SECRET=...` |
| 401 en llamadas a srv-contratacion | `INTERNAL_SERVICE_SECRET` no coincide | sincronizar entre ambas apps |
| CORS error en frontend | `ALLOWED_ORIGINS` no incluye dominio Netlify | agregar en config |
| BD vacia | `init.sql` no ejecutado | `heroku pg:psql < scripts/init.sql` |
