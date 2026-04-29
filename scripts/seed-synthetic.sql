-- ============================================================================
-- CUA-BUK Workflow IA - Datos sinteticos para flujo Book->Workflow->App
-- ============================================================================
--
--   Carga datos de ejemplo para que el cliente Politropia pueda probar el
--   sistema end-to-end sin necesidad de credenciales BUK/SAP/AzureAD reales.
--
--   Como ejecutar:
--     psql $DATABASE_URL -f scripts/init.sql           # primero el schema
--     psql $DATABASE_URL -f scripts/seed-synthetic.sql # luego los datos
--
--   Que crea:
--     - 1 usuario admin (admin@clinicauandes.cl / admin123)
--     - 5 roles RBAC seed (admin, cargo, bd, cuenta, visualizar)
--     - 5 contrataciones de ejemplo en distintos estados FSM
--     - 3 workflows en estados representativos (CREADO, VALIDANDO_BP, FINALIZADO)
--     - Catalogo cargo_his_catalogo poblado con 8 cargos
-- ============================================================================

BEGIN;

-- ============================================================================
-- 1. Roles seed
-- ============================================================================
INSERT INTO usuarios.roles (nombre, descripcion) VALUES
    ('admin',      'Acceso total al sistema'),
    ('cargo',      'Validacion de cargo y creacion de usuarios'),
    ('bd',         'Validacion BP en SAP TrakCare'),
    ('cuenta',     'Validacion de cuentas Azure AD'),
    ('visualizar', 'Solo lectura')
ON CONFLICT (nombre) DO NOTHING;


-- ============================================================================
-- 2. Permisos granulares
-- ============================================================================
INSERT INTO usuarios.permissions (nombre, descripcion, recurso, accion) VALUES
    ('contrataciones:read',     'Leer contrataciones',          'contrataciones', 'read'),
    ('contrataciones:write',    'Crear/editar contrataciones',  'contrataciones', 'write'),
    ('contrataciones:delete',   'Eliminar contrataciones',      'contrataciones', 'delete'),
    ('validaciones:read',       'Leer validaciones',            'validaciones',   'read'),
    ('validaciones:write',      'Crear/editar validaciones',    'validaciones',   'write'),
    ('validaciones:approve',    'Aprobar validaciones',         'validaciones',   'approve'),
    ('reportes:read',           'Leer reportes',                'reportes',       'read'),
    ('usuarios:manage',         'Administrar usuarios',         'usuarios',       'manage')
ON CONFLICT (nombre) DO NOTHING;


-- ============================================================================
-- 3. Usuario admin demo
--    email:    admin@clinicauandes.cl
--    password: admin123  (bcrypt hash precalculado, cost=10)
-- ============================================================================
INSERT INTO usuarios.users (email, password_hash, nombre, apellido, activo, mfa_enabled) VALUES
    ('admin@clinicauandes.cl', '$2a$10$rBV2JDeWW3.vKyeQcM8fFOX8bw5HKYXpd6oHzXPWZ9C4cGvJWVEey', 'Admin', 'Demo', true, false),
    ('cargo@clinicauandes.cl', '$2a$10$rBV2JDeWW3.vKyeQcM8fFOX8bw5HKYXpd6oHzXPWZ9C4cGvJWVEey', 'Validador', 'Cargo', true, false)
ON CONFLICT (email) DO NOTHING;


-- ============================================================================
-- 4. Asignar rol admin al usuario admin
-- ============================================================================
INSERT INTO usuarios.user_roles (user_id, role_id)
SELECT u.id, r.id
FROM usuarios.users u, usuarios.roles r
WHERE u.email = 'admin@clinicauandes.cl' AND r.nombre = 'admin'
ON CONFLICT (user_id, role_id) DO NOTHING;

INSERT INTO usuarios.user_roles (user_id, role_id)
SELECT u.id, r.id
FROM usuarios.users u, usuarios.roles r
WHERE u.email = 'cargo@clinicauandes.cl' AND r.nombre = 'cargo'
ON CONFLICT (user_id, role_id) DO NOTHING;


-- ============================================================================
-- 5. Catalogo de cargos (Book de cargos para dropdown)
-- ============================================================================
INSERT INTO contratacion.cargo_his_catalogo (codigo, nombre, activo) VALUES
    ('MED-INT', 'Medico Internista',          true),
    ('MED-CIR', 'Medico Cirujano',            true),
    ('ENF-UCI', 'Enfermero UCI',              true),
    ('ENF-GEN', 'Enfermero General',          true),
    ('TEC-PAR', 'Tecnico Paramedico',         true),
    ('ADM-ADM', 'Administrativo',             true),
    ('ADM-RHU', 'Administrativo RRHH',        true),
    ('SOP-TIC', 'Soporte TI',                 true)
ON CONFLICT (codigo) DO NOTHING;


-- ============================================================================
-- 6. Contrataciones de ejemplo (Workflow inputs)
-- ============================================================================
INSERT INTO contratacion.contrataciones
    (idta, origen, tipo_solicitud, tipo_contrato, estado_clinica, estado_seguridad, estado_email,
     nombre, apellido1, apellido2, rut, cargo_rrhh, fecha_ingreso, fecha_inicio_contrato,
     bossfullname, bossemail)
VALUES
    ('TA-1001', 'manual', 'SAP',   'Indefinido',  'Enable',    '',           '',           'Maria',     'Gonzalez', 'Perez',  '12345678-9', 'Medico Internista',     '2026-05-01', '2026-05-01', 'Carlos Ruiz Tapia',   'cruiz@clinicauandes.cl'),
    ('TA-1002', 'buk',    'SAP',   'PlazoFijo',   'Seguridad', 'EnableBP',   '',           'Juan',      'Munoz',    'Silva',  '98765432-1', 'Enfermero UCI',         '2026-05-05', '2026-05-05', 'Ana Lopez Fernandez', 'alopez@clinicauandes.cl'),
    ('TA-1003', 'manual', 'NoSAP', 'Honorarios',  'Enable',    '',           'Manual',     'Catalina',  'Rojas',    'Diaz',   '11222333-4', 'Administrativa',        '2026-05-10', '2026-05-10', 'Pedro Soto Castillo', 'psoto@clinicauandes.cl'),
    ('TA-1004', 'manual', 'SAP',   'Indefinido',  'Disable',   'FinSapManual','Finalizado','Pedro',     'Sanchez',  'Vargas', '15555666-7', 'Tecnico Paramedico',    '2026-04-01', '2026-04-01', 'Laura Castro Mena',   'lcastro@clinicauandes.cl'),
    ('TA-1005', 'buk',    'NoSAP', 'PlazoFijo',   'Enable',    'FinCuenta',  'Finalizado', 'Sofia',     'Vega',     'Soto',   '17777888-K', 'Soporte TI',            '2026-04-15', '2026-04-15', 'Diego Vidal Pizarro', 'dvidal@clinicauandes.cl')
ON CONFLICT (idta) DO NOTHING;


-- ============================================================================
-- 7. Workflows asociados (estado FSM por contratacion)
-- ============================================================================
INSERT INTO contratacion.workflows (contratacion_id, tipo_solicitud, estado_actual, xstate_snapshot)
SELECT c.id, c.tipo_solicitud,
    CASE c.idta
        WHEN 'TA-1001' THEN 'CREADO'
        WHEN 'TA-1002' THEN 'CREANDO_BP'
        WHEN 'TA-1003' THEN 'INTERVENCION_MANUAL'
        WHEN 'TA-1004' THEN 'FINALIZADO'
        WHEN 'TA-1005' THEN 'FINALIZADO'
    END,
    jsonb_build_object('idta', c.idta, 'demo', true)
FROM contratacion.contrataciones c
WHERE c.idta IN ('TA-1001','TA-1002','TA-1003','TA-1004','TA-1005')
  AND NOT EXISTS (SELECT 1 FROM contratacion.workflows w WHERE w.contratacion_id = c.id);


-- ============================================================================
-- 8. Validacion cargo de ejemplo (TA-1002)
-- ============================================================================
INSERT INTO contratacion.validacion_cargo_form
    (contratacion_id, cargo, area, centro_costo, jefe_directo, jefe_email,
     fecha_inicio, fecha_termino, tipo_contrato, jornada, validado, validado_por, validado_at)
SELECT c.id, 'Enfermero UCI', 'UCI', 'CC-UCI-01', 'Ana Lopez Fernandez', 'alopez@clinicauandes.cl',
    '2026-05-05', '2027-05-05', 'PlazoFijo'::contratacion.tipo_contrato, 'Diurno 44h',
    true, 'cargo@clinicauandes.cl', now()
FROM contratacion.contrataciones c
WHERE c.idta = 'TA-1002'
  AND NOT EXISTS (SELECT 1 FROM contratacion.validacion_cargo_form v WHERE v.contratacion_id = c.id);


-- ============================================================================
-- 9. Auditoria de ejemplo
-- ============================================================================
INSERT INTO contratacion.auditoria_workflow
    (contratacion_id, paso_wf, usuario_ejecutor, detalle, estado_anterior, estado_nuevo)
SELECT c.id, 'CONTRATACION_CREADA', 'admin@clinicauandes.cl',
       'Contratacion creada via seed sintetico', NULL, 'CREADO'
FROM contratacion.contrataciones c
WHERE c.idta IN ('TA-1001','TA-1002','TA-1003','TA-1004','TA-1005');


-- ============================================================================
-- 10. Cache BUK de ejemplo (datos que llegarian del adp-gateway)
-- ============================================================================
INSERT INTO contratacion.usuario_api_buk
    (rut, nombre, apellido, email, cargo, area, fecha_ingreso, boss_full_name, boss_email, raw_data)
VALUES
    ('12345678-9', 'Maria',    'Gonzalez Perez',  'maria.gonzalez@clinicauandes.cl',  'Medico Internista', 'Medicina Interna', '2020-03-15', 'Dr. Carlos Ruiz Tapia',  'cruiz@clinicauandes.cl',  '{"source":"buk_mock"}'::jsonb),
    ('98765432-1', 'Juan',     'Munoz Silva',     'juan.munoz@clinicauandes.cl',     'Enfermero UCI',     'UCI',              '2019-07-01', 'Dra. Ana Lopez Fernandez','alopez@clinicauandes.cl', '{"source":"buk_mock"}'::jsonb),
    ('11222333-4', 'Catalina', 'Rojas Diaz',      'catalina.rojas@clinicauandes.cl', 'Administrativa',    'Admision',         '2021-11-20', 'Pedro Soto Castillo',     'psoto@clinicauandes.cl',  '{"source":"buk_mock"}'::jsonb)
ON CONFLICT DO NOTHING;


-- ============================================================================
-- 11. Refrescar vista materializada
-- ============================================================================
REFRESH MATERIALIZED VIEW reportes.v_historico;


COMMIT;


-- ============================================================================
-- Validacion: deberian salir 5 contrataciones, 5 workflows, 1 admin
-- ============================================================================
--   SELECT count(*) FROM contratacion.contrataciones;             -- 5
--   SELECT estado_actual, count(*) FROM contratacion.workflows GROUP BY estado_actual;
--   SELECT email FROM usuarios.users;                             -- admin@..., cargo@...
--   SELECT * FROM reportes.v_historico LIMIT 5;
-- ============================================================================
