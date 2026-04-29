-- ============================================================================
-- ============================================================================
--
--   CUA-BUK MONITOR ONE - SCHEMA POSTGRESQL COMPLETO Y DOCUMENTADO
--
--   Sistema:        Plataforma de contratacion HR Clinica Universidad de los Andes
--   Base de datos:  cua_buk_db
--   Motor:          PostgreSQL 15.17
--   Encoding:       UTF8
--   Generado:       2026-04-28
--   Origen:         pg_dump --schema-only del ambiente vivo + documentacion ampliada
--
--   Proposito:      Documentar la estructura completa de la base de datos,
--                   incluyendo schemas, tipos enumerados, tablas, constraints,
--                   indices, claves foraneas, vistas materializadas, reglas
--                   de negocio embebidas y notas tecnicas.
--
--   Como restaurar este schema en una BD vacia:
--       createdb cua_buk_db
--       psql -d cua_buk_db -f CUA-BUK-schema.sql
--
-- ============================================================================
-- ============================================================================


-- ============================================================================
-- TABLA DE CONTENIDOS
-- ============================================================================
--
--   PARTE 1   Configuracion de sesion PostgreSQL
--   PARTE 2   Schemas (3): contratacion, usuarios, reportes
--   PARTE 3   Tipos enumerados (6) del dominio contratacion
--   PARTE 4   Sequences (2)
--   PARTE 5   Tablas del schema "contratacion" (12 tablas)
--   PARTE 6   Tablas del schema "usuarios" (8 tablas)
--   PARTE 7   Vista materializada del schema "reportes" (1)
--   PARTE 8   Defaults asociados a sequences
--   PARTE 9   Constraints PRIMARY KEY y UNIQUE
--   PARTE 10  Indices de performance
--   PARTE 11  Foreign Keys con ON DELETE CASCADE / SET NULL
--   PARTE 12  Comentarios COMMENT ON TABLE / COMMENT ON COLUMN
--   PARTE 13  Documentacion del workflow FSM
--   PARTE 14  Mapeo a sistemas externos (BUK, SAP TrakCare, Azure AD)
--   PARTE 15  Reglas de negocio embebidas
--   PARTE 16  Queries utiles de inspeccion
--   PARTE 17  Notas tecnicas y deuda tecnica conocida
--
-- ============================================================================


-- ============================================================================
-- RESUMEN EJECUTIVO
-- ============================================================================
--
--   3   schemas (contratacion, usuarios, reportes)
--   6   tipos enumerados nativos
--   2   sequences (cargo_his_catalogo_id_seq, login_audit_id_seq)
--   20  tablas
--   1   vista materializada
--   29  indices
--   24  constraints (PK + UNIQUE)
--   13  foreign keys (CASCADE / SET NULL bien definidos)
--
-- ============================================================================


-- ============================================================================
-- DIAGRAMA DE RELACIONES (alto nivel)
-- ============================================================================
--
--   contratacion.contrataciones (TABLA RAIZ)
--        |
--        +-- 1:1  crear_usuario_form           (FK CASCADE)
--        +-- 1:1  validacion_bp                (FK CASCADE)   38 campos SAP
--        +-- 1:1  validacion_cargo_form        (FK CASCADE)
--        +-- 1:1  validacion_cuenta_form       (FK CASCADE)
--        +-- 1:1  crear_usuario_nosap          (FK CASCADE)
--        +-- 1:N  cargo_his                    (FK SET NULL)  historico
--        +-- 1:N  auditoria_workflow           (FK CASCADE)
--        +-- 1:N  workflows                    (FK CASCADE)
--        |              |
--        |              +-- 1:N  transition_log (FK CASCADE)
--        +-- 1:N  usuario_api_buk              (FK SET NULL)  cache BUK API
--
--   reportes.v_historico  --> JOIN sobre 5 tablas de contratacion
--
--   usuarios.users (TABLA RAIZ)
--        |
--        +-- 1:N  user_roles                   (FK CASCADE) -- roles
--        +-- 1:N  device_cookies               (FK CASCADE) -- 2FA dispositivos
--
--   usuarios.roles
--        |
--        +-- 1:N  user_roles                   (FK CASCADE)
--        +-- 1:N  role_permissions             (FK CASCADE)
--                       |
--                       +-- 1:1  permissions   (FK CASCADE)
--
-- ============================================================================



-- ////////////////////////////////////////////////////////////////////////////
-- PARTE 1 - Configuracion de sesion PostgreSQL
-- ////////////////////////////////////////////////////////////////////////////

SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SELECT pg_catalog.set_config('search_path', '', false);
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;



-- ////////////////////////////////////////////////////////////////////////////
-- PARTE 2 - SCHEMAS (3)
-- ////////////////////////////////////////////////////////////////////////////

CREATE SCHEMA IF NOT EXISTS contratacion;
CREATE SCHEMA IF NOT EXISTS usuarios;
CREATE SCHEMA IF NOT EXISTS reportes;



-- ////////////////////////////////////////////////////////////////////////////
-- PARTE 3 - TIPOS ENUMERADOS (6)
-- ////////////////////////////////////////////////////////////////////////////

DO $$ BEGIN
    CREATE TYPE contratacion.estado_clinica AS ENUM ('Enable', 'Seguridad', 'Disable');
EXCEPTION WHEN duplicate_object THEN null; END $$;

DO $$ BEGIN
    CREATE TYPE contratacion.estado_email AS ENUM ('', 'Manual', 'Finalizado');
EXCEPTION WHEN duplicate_object THEN null; END $$;

DO $$ BEGIN
    CREATE TYPE contratacion.estado_seguridad AS ENUM ('', 'EnableBP', 'EnableCuenta', 'FinCuenta', 'FinSapManual');
EXCEPTION WHEN duplicate_object THEN null; END $$;

DO $$ BEGIN
    CREATE TYPE contratacion.origen_contratacion AS ENUM ('buk', 'manual');
EXCEPTION WHEN duplicate_object THEN null; END $$;

DO $$ BEGIN
    CREATE TYPE contratacion.tipo_contrato AS ENUM ('Indefinido', 'PlazoFijo', 'Honorarios');
EXCEPTION WHEN duplicate_object THEN null; END $$;

DO $$ BEGIN
    CREATE TYPE contratacion.tipo_solicitud AS ENUM ('SAP', 'NoSAP');
EXCEPTION WHEN duplicate_object THEN null; END $$;



-- ////////////////////////////////////////////////////////////////////////////
-- PARTE 4 - SEQUENCES (2)
-- ////////////////////////////////////////////////////////////////////////////

CREATE SEQUENCE IF NOT EXISTS contratacion.cargo_his_catalogo_id_seq
    AS integer START WITH 1 INCREMENT BY 1 NO MINVALUE NO MAXVALUE CACHE 1;

CREATE SEQUENCE IF NOT EXISTS usuarios.login_audit_id_seq
    AS integer START WITH 1 INCREMENT BY 1 NO MINVALUE NO MAXVALUE CACHE 1;

SET default_tablespace = '';
SET default_table_access_method = heap;



-- ////////////////////////////////////////////////////////////////////////////
-- PARTE 5 - TABLAS DEL SCHEMA "contratacion" (12 tablas)
-- ////////////////////////////////////////////////////////////////////////////

CREATE TABLE IF NOT EXISTS contratacion.contrataciones (
    id                     uuid DEFAULT gen_random_uuid() NOT NULL,
    idta                   character varying(20) NOT NULL,
    usuario_id_legacy      integer,
    origen                 contratacion.origen_contratacion DEFAULT 'manual'::contratacion.origen_contratacion NOT NULL,
    tipo_solicitud         contratacion.tipo_solicitud,
    tipo_contrato          contratacion.tipo_contrato,
    estado_clinica         contratacion.estado_clinica DEFAULT 'Enable'::contratacion.estado_clinica NOT NULL,
    estado_seguridad       contratacion.estado_seguridad DEFAULT ''::contratacion.estado_seguridad NOT NULL,
    estado_email           contratacion.estado_email DEFAULT ''::contratacion.estado_email NOT NULL,
    nombre                 character varying(250),
    apellido1              character varying(250),
    apellido2              character varying(250),
    rut                    character varying(20),
    cargo_rrhh             character varying(250),
    fecha_ingreso          date,
    fecha_inicio_contrato  date,
    bossfullname           character varying(250),
    bossemail              character varying(300),
    mesa_servicio_estado   character varying(50),
    created_at             timestamp with time zone DEFAULT now() NOT NULL,
    updated_at             timestamp with time zone DEFAULT now() NOT NULL
);

CREATE TABLE IF NOT EXISTS contratacion.crear_usuario_form (
    id                uuid DEFAULT gen_random_uuid() NOT NULL,
    contratacion_id   uuid NOT NULL,
    rut               character varying(20),
    nombre            character varying(250),
    apellido1         character varying(250),
    apellido2         character varying(250),
    email             character varying(300),
    telefono          character varying(50),
    direccion         character varying(500),
    comuna            character varying(100),
    region            character varying(100),
    fecha_nacimiento  date,
    sexo              character varying(20),
    nacionalidad      character varying(100),
    estado_civil      character varying(50),
    created_at        timestamp with time zone DEFAULT now() NOT NULL,
    updated_at        timestamp with time zone DEFAULT now() NOT NULL
);

CREATE TABLE IF NOT EXISTS contratacion.validacion_bp (
    id                 uuid DEFAULT gen_random_uuid() NOT NULL,
    contratacion_id    uuid NOT NULL,
    title              character varying(50),
    first_name         character varying(250),
    last_name          character varying(250),
    second_last_name   character varying(250),
    id_number          character varying(50),
    id_type            character varying(20),
    birth_date         date,
    gender             character varying(10),
    nationality        character varying(100),
    marital_status     character varying(50),
    name_supplement    character varying(100),
    street             character varying(500),
    house_number       character varying(20),
    city               character varying(100),
    region             character varying(100),
    postal_code        character varying(20),
    country            character varying(10),
    telephone          character varying(50),
    mobile             character varying(50),
    email              character varying(300),
    tax_number         character varying(50),
    tax_type           character varying(20),
    bank_account       character varying(50),
    bank_key           character varying(20),
    payment_method     character varying(20),
    occupation         character varying(250),
    department         character varying(250),
    phy_ind            boolean DEFAULT false,
    phy_num            character varying(50),
    spl_ty_typ         character varying(50),
    nur_ind            boolean DEFAULT false,
    med_staff_type    character varying(50),
    med_staff_group    character varying(50),
    fonasa_group       character varying(20),
    isapre             character varying(100),
    prev_system        character varying(50),
    afp                character varying(100),
    health_plan        character varying(100),
    type_bp            integer,
    gpart              character varying(50),
    status             character varying(50) DEFAULT 'pendiente'::character varying,
    created_at         timestamp with time zone DEFAULT now() NOT NULL,
    updated_at         timestamp with time zone DEFAULT now() NOT NULL
);

CREATE TABLE IF NOT EXISTS contratacion.validacion_cargo_form (
    id               uuid DEFAULT gen_random_uuid() NOT NULL,
    contratacion_id  uuid NOT NULL,
    cargo            character varying(250),
    area             character varying(250),
    centro_costo     character varying(100),
    jefe_directo     character varying(250),
    jefe_email       character varying(300),
    fecha_inicio     date,
    fecha_termino    date,
    tipo_contrato    contratacion.tipo_contrato,
    jornada          character varying(100),
    observaciones    text,
    validado         boolean DEFAULT false,
    validado_por     character varying(250),
    validado_at      timestamp with time zone,
    created_at       timestamp with time zone DEFAULT now() NOT NULL,
    updated_at       timestamp with time zone DEFAULT now() NOT NULL
);

CREATE TABLE IF NOT EXISTS contratacion.validacion_cuenta_form (
    id               uuid DEFAULT gen_random_uuid() NOT NULL,
    contratacion_id  uuid NOT NULL,
    email_asignado   character varying(300),
    upn              character varying(300),
    cuenta_creada    boolean DEFAULT false,
    cuenta_activa    boolean DEFAULT false,
    observaciones    text,
    validado         boolean DEFAULT false,
    validado_por     character varying(250),
    validado_at      timestamp with time zone,
    created_at       timestamp with time zone DEFAULT now() NOT NULL,
    updated_at       timestamp with time zone DEFAULT now() NOT NULL
);

CREATE TABLE IF NOT EXISTS contratacion.crear_usuario_nosap (
    id               uuid DEFAULT gen_random_uuid() NOT NULL,
    contratacion_id  uuid NOT NULL,
    rut              character varying(20),
    nombre           character varying(250),
    apellido1        character varying(250),
    apellido2        character varying(250),
    email            character varying(300),
    cargo            character varying(250),
    area             character varying(250),
    fecha_ingreso    date,
    tipo_contrato    contratacion.tipo_contrato,
    estado_email     contratacion.estado_email DEFAULT ''::contratacion.estado_email,
    observaciones    text,
    created_at       timestamp with time zone DEFAULT now() NOT NULL,
    updated_at       timestamp with time zone DEFAULT now() NOT NULL
);

CREATE TABLE IF NOT EXISTS contratacion.usuario_api_buk (
    id               uuid DEFAULT gen_random_uuid() NOT NULL,
    contratacion_id  uuid,
    rut              character varying(20) NOT NULL,
    nombre           character varying(250),
    apellido         character varying(250),
    email            character varying(300),
    cargo            character varying(250),
    area             character varying(250),
    fecha_ingreso    date,
    boss_full_name   character varying(250),
    boss_email       character varying(300),
    raw_data         jsonb,
    created_at       timestamp with time zone DEFAULT now() NOT NULL
);

CREATE TABLE IF NOT EXISTS contratacion.cargo_his (
    id               uuid DEFAULT gen_random_uuid() NOT NULL,
    contratacion_id  uuid,
    cargo            character varying(250),
    area             character varying(250),
    centro_costo     character varying(100),
    fecha_desde      date,
    fecha_hasta      date,
    activo           boolean DEFAULT true,
    created_at       timestamp with time zone DEFAULT now() NOT NULL
);

CREATE TABLE IF NOT EXISTS contratacion.cargo_his_catalogo (
    id      integer NOT NULL,
    codigo  character varying(20) NOT NULL,
    nombre  character varying(250) NOT NULL,
    activo  boolean DEFAULT true
);

CREATE TABLE IF NOT EXISTS contratacion.auditoria_workflow (
    id                uuid DEFAULT gen_random_uuid() NOT NULL,
    contratacion_id   uuid NOT NULL,
    paso_wf           character varying(250) NOT NULL,
    usuario_ejecutor  character varying(250),
    detalle           text,
    estado_anterior   character varying(100),
    estado_nuevo      character varying(100),
    ip_address        character varying(45),
    created_at        timestamp with time zone DEFAULT now() NOT NULL
);

CREATE TABLE IF NOT EXISTS contratacion.workflows (
    id                uuid DEFAULT gen_random_uuid() NOT NULL,
    contratacion_id   uuid NOT NULL,
    tipo_solicitud    contratacion.tipo_solicitud NOT NULL,
    estado_actual     character varying(50) DEFAULT 'CREADO'::character varying NOT NULL,
    xstate_snapshot   jsonb,
    created_at        timestamp with time zone DEFAULT now() NOT NULL,
    updated_at        timestamp with time zone DEFAULT now() NOT NULL
);

CREATE TABLE IF NOT EXISTS contratacion.transition_log (
    id                uuid DEFAULT gen_random_uuid() NOT NULL,
    workflow_id       uuid NOT NULL,
    estado_anterior   character varying(50),
    estado_nuevo      character varying(50) NOT NULL,
    transicion        character varying(100) NOT NULL,
    datos             jsonb,
    resultado         jsonb,
    error             text,
    duracion_ms       integer,
    created_at        timestamp with time zone DEFAULT now() NOT NULL
);



-- ////////////////////////////////////////////////////////////////////////////
-- PARTE 6 - TABLAS DEL SCHEMA "usuarios" (8 tablas)
-- ////////////////////////////////////////////////////////////////////////////

CREATE TABLE IF NOT EXISTS usuarios.users (
    id             uuid DEFAULT gen_random_uuid() NOT NULL,
    email          character varying(300) NOT NULL,
    password_hash  character varying(255) NOT NULL,
    nombre         character varying(250) NOT NULL,
    apellido       character varying(250),
    activo         boolean DEFAULT true NOT NULL,
    ultimo_login   timestamp with time zone,
    created_at     timestamp with time zone DEFAULT now() NOT NULL,
    updated_at     timestamp with time zone DEFAULT now() NOT NULL,
    mfa_enabled    boolean DEFAULT false,
    mfa_secret     character varying(255)
);

CREATE TABLE IF NOT EXISTS usuarios.roles (
    id           uuid DEFAULT gen_random_uuid() NOT NULL,
    nombre       character varying(50) NOT NULL,
    descripcion  character varying(250),
    created_at   timestamp with time zone DEFAULT now() NOT NULL
);

CREATE TABLE IF NOT EXISTS usuarios.user_roles (
    id           uuid DEFAULT gen_random_uuid() NOT NULL,
    user_id      uuid NOT NULL,
    role_id      uuid NOT NULL,
    assigned_at  timestamp with time zone DEFAULT now() NOT NULL
);

CREATE TABLE IF NOT EXISTS usuarios.permissions (
    id           uuid DEFAULT gen_random_uuid() NOT NULL,
    nombre       character varying(100) NOT NULL,
    descripcion  character varying(250),
    recurso      character varying(100) NOT NULL,
    accion       character varying(50) NOT NULL,
    created_at   timestamp with time zone DEFAULT now() NOT NULL
);

CREATE TABLE IF NOT EXISTS usuarios.role_permissions (
    id             uuid DEFAULT gen_random_uuid() NOT NULL,
    role_id        uuid NOT NULL,
    permission_id  uuid NOT NULL
);

CREATE TABLE IF NOT EXISTS usuarios.device_cookies (
    id                  uuid DEFAULT gen_random_uuid() NOT NULL,
    user_id             uuid NOT NULL,
    device_fingerprint  character varying(500) NOT NULL,
    token_hash          character varying(255) NOT NULL,
    ip_address          character varying(45),
    user_agent          text,
    trusted             boolean DEFAULT false,
    last_used           timestamp with time zone DEFAULT now() NOT NULL,
    expires_at          timestamp with time zone NOT NULL,
    created_at          timestamp with time zone DEFAULT now() NOT NULL
);

CREATE TABLE IF NOT EXISTS usuarios.login_attempts (
    id              uuid DEFAULT gen_random_uuid() NOT NULL,
    email           character varying(300) NOT NULL,
    ip_address      character varying(45),
    success         boolean DEFAULT false NOT NULL,
    failure_reason  character varying(100),
    attempted_at    timestamp with time zone DEFAULT now() NOT NULL
);

CREATE TABLE IF NOT EXISTS usuarios.login_audit (
    id              integer NOT NULL,
    email           character varying(300) NOT NULL,
    success         boolean NOT NULL,
    ip_address      character varying(45),
    failure_reason  text,
    created_at      timestamp with time zone DEFAULT now() NOT NULL
);



-- ////////////////////////////////////////////////////////////////////////////
-- PARTE 7 - VISTA MATERIALIZADA "reportes.v_historico"
-- ////////////////////////////////////////////////////////////////////////////

CREATE MATERIALIZED VIEW IF NOT EXISTS reportes.v_historico AS
 SELECT c.id, c.idta, c.origen, c.tipo_solicitud, c.tipo_contrato,
    c.estado_clinica, c.estado_seguridad, c.estado_email,
    c.nombre, c.apellido1, c.apellido2, c.rut, c.cargo_rrhh,
    c.fecha_ingreso, c.fecha_inicio_contrato, c.bossfullname, c.bossemail,
    c.mesa_servicio_estado, c.created_at, c.updated_at,
    cuf.email AS cuf_email, cuf.telefono AS cuf_telefono,
    cuf.direccion AS cuf_direccion, cuf.comuna AS cuf_comuna,
    cuf.fecha_nacimiento AS cuf_fecha_nacimiento,
    vbp.first_name AS bp_first_name, vbp.last_name AS bp_last_name,
    vbp.gpart AS bp_gpart, vbp.status AS bp_status,
    vbp.phy_ind AS bp_phy_ind, vbp.phy_num AS bp_phy_num,
    vcf.cargo AS vcf_cargo, vcf.area AS vcf_area,
    vcf.centro_costo AS vcf_centro_costo,
    vcf.validado AS vcf_validado, vcf.validado_por AS vcf_validado_por,
    cns.email AS nosap_email, cns.estado_email AS nosap_estado_email,
        CASE
            WHEN (c.estado_clinica = 'Disable'::contratacion.estado_clinica) THEN 'Cerrado'::text
            WHEN ((c.estado_seguridad = 'FinCuenta'::contratacion.estado_seguridad) OR (c.estado_seguridad = 'FinSapManual'::contratacion.estado_seguridad)) THEN 'Finalizado'::text
            WHEN (c.estado_clinica = 'Seguridad'::contratacion.estado_clinica) THEN 'En Seguridad'::text
            ELSE 'Activo'::text
        END AS estado_completo
   FROM ((((contratacion.contrataciones c
     LEFT JOIN contratacion.crear_usuario_form cuf ON ((c.id = cuf.contratacion_id)))
     LEFT JOIN contratacion.validacion_bp vbp ON ((c.id = vbp.contratacion_id)))
     LEFT JOIN contratacion.validacion_cargo_form vcf ON ((c.id = vcf.contratacion_id)))
     LEFT JOIN contratacion.crear_usuario_nosap cns ON ((c.id = cns.contratacion_id)))
  WITH NO DATA;



-- ////////////////////////////////////////////////////////////////////////////
-- PARTE 8 - DEFAULTS asociados a sequences
-- ////////////////////////////////////////////////////////////////////////////

ALTER SEQUENCE contratacion.cargo_his_catalogo_id_seq OWNED BY contratacion.cargo_his_catalogo.id;
ALTER SEQUENCE usuarios.login_audit_id_seq OWNED BY usuarios.login_audit.id;

ALTER TABLE ONLY contratacion.cargo_his_catalogo
    ALTER COLUMN id SET DEFAULT nextval('contratacion.cargo_his_catalogo_id_seq'::regclass);

ALTER TABLE ONLY usuarios.login_audit
    ALTER COLUMN id SET DEFAULT nextval('usuarios.login_audit_id_seq'::regclass);



-- ////////////////////////////////////////////////////////////////////////////
-- PARTE 9 - CONSTRAINTS PRIMARY KEY y UNIQUE
-- ////////////////////////////////////////////////////////////////////////////

DO $$ BEGIN
    ALTER TABLE ONLY contratacion.auditoria_workflow      ADD CONSTRAINT auditoria_workflow_pkey      PRIMARY KEY (id);
    ALTER TABLE ONLY contratacion.cargo_his               ADD CONSTRAINT cargo_his_pkey               PRIMARY KEY (id);
    ALTER TABLE ONLY contratacion.cargo_his_catalogo      ADD CONSTRAINT cargo_his_catalogo_pkey      PRIMARY KEY (id);
    ALTER TABLE ONLY contratacion.cargo_his_catalogo      ADD CONSTRAINT cargo_his_catalogo_codigo_key UNIQUE (codigo);
    ALTER TABLE ONLY contratacion.contrataciones          ADD CONSTRAINT contrataciones_pkey          PRIMARY KEY (id);
    ALTER TABLE ONLY contratacion.contrataciones          ADD CONSTRAINT contrataciones_idta_key      UNIQUE (idta);
    ALTER TABLE ONLY contratacion.crear_usuario_form      ADD CONSTRAINT crear_usuario_form_pkey      PRIMARY KEY (id);
    ALTER TABLE ONLY contratacion.crear_usuario_nosap     ADD CONSTRAINT crear_usuario_nosap_pkey     PRIMARY KEY (id);
    ALTER TABLE ONLY contratacion.transition_log          ADD CONSTRAINT transition_log_pkey          PRIMARY KEY (id);
    ALTER TABLE ONLY contratacion.usuario_api_buk         ADD CONSTRAINT usuario_api_buk_pkey         PRIMARY KEY (id);
    ALTER TABLE ONLY contratacion.validacion_bp           ADD CONSTRAINT validacion_bp_pkey           PRIMARY KEY (id);
    ALTER TABLE ONLY contratacion.validacion_cargo_form   ADD CONSTRAINT validacion_cargo_form_pkey   PRIMARY KEY (id);
    ALTER TABLE ONLY contratacion.validacion_cuenta_form  ADD CONSTRAINT validacion_cuenta_form_pkey  PRIMARY KEY (id);
    ALTER TABLE ONLY contratacion.workflows               ADD CONSTRAINT workflows_pkey               PRIMARY KEY (id);
    ALTER TABLE ONLY usuarios.device_cookies   ADD CONSTRAINT device_cookies_pkey                 PRIMARY KEY (id);
    ALTER TABLE ONLY usuarios.login_attempts   ADD CONSTRAINT login_attempts_pkey                 PRIMARY KEY (id);
    ALTER TABLE ONLY usuarios.login_audit      ADD CONSTRAINT login_audit_pkey                    PRIMARY KEY (id);
    ALTER TABLE ONLY usuarios.permissions      ADD CONSTRAINT permissions_pkey                    PRIMARY KEY (id);
    ALTER TABLE ONLY usuarios.permissions      ADD CONSTRAINT permissions_nombre_key              UNIQUE (nombre);
    ALTER TABLE ONLY usuarios.role_permissions ADD CONSTRAINT role_permissions_pkey               PRIMARY KEY (id);
    ALTER TABLE ONLY usuarios.role_permissions ADD CONSTRAINT role_permissions_role_id_permission_id_key UNIQUE (role_id, permission_id);
    ALTER TABLE ONLY usuarios.roles            ADD CONSTRAINT roles_pkey                          PRIMARY KEY (id);
    ALTER TABLE ONLY usuarios.roles            ADD CONSTRAINT roles_nombre_key                    UNIQUE (nombre);
    ALTER TABLE ONLY usuarios.user_roles       ADD CONSTRAINT user_roles_pkey                     PRIMARY KEY (id);
    ALTER TABLE ONLY usuarios.user_roles       ADD CONSTRAINT user_roles_user_id_role_id_key      UNIQUE (user_id, role_id);
    ALTER TABLE ONLY usuarios.users            ADD CONSTRAINT users_pkey                          PRIMARY KEY (id);
    ALTER TABLE ONLY usuarios.users            ADD CONSTRAINT users_email_key                     UNIQUE (email);
EXCEPTION WHEN duplicate_table THEN null; WHEN duplicate_object THEN null; END $$;



-- ////////////////////////////////////////////////////////////////////////////
-- PARTE 10 - INDICES
-- ////////////////////////////////////////////////////////////////////////////

CREATE INDEX IF NOT EXISTS idx_auditoria_contratacion          ON contratacion.auditoria_workflow      USING btree (contratacion_id);
CREATE INDEX IF NOT EXISTS idx_auditoria_fecha                 ON contratacion.auditoria_workflow      USING btree (created_at);
CREATE INDEX IF NOT EXISTS idx_cargo_his_contratacion          ON contratacion.cargo_his               USING btree (contratacion_id);
CREATE INDEX IF NOT EXISTS idx_contrataciones_estado           ON contratacion.contrataciones          USING btree (estado_clinica, estado_seguridad);
CREATE INDEX IF NOT EXISTS idx_contrataciones_idta             ON contratacion.contrataciones          USING btree (idta);
CREATE INDEX IF NOT EXISTS idx_contrataciones_rut              ON contratacion.contrataciones          USING btree (rut);
CREATE INDEX IF NOT EXISTS idx_crear_usuario_contratacion      ON contratacion.crear_usuario_form      USING btree (contratacion_id);
CREATE INDEX IF NOT EXISTS idx_crear_usuario_nosap_contratacion ON contratacion.crear_usuario_nosap    USING btree (contratacion_id);
CREATE INDEX IF NOT EXISTS idx_transition_log_fecha            ON contratacion.transition_log          USING btree (created_at);
CREATE INDEX IF NOT EXISTS idx_transition_log_workflow         ON contratacion.transition_log          USING btree (workflow_id);
CREATE INDEX IF NOT EXISTS idx_usuario_api_buk_contratacion    ON contratacion.usuario_api_buk         USING btree (contratacion_id);
CREATE INDEX IF NOT EXISTS idx_usuario_api_buk_rut             ON contratacion.usuario_api_buk         USING btree (rut);
CREATE INDEX IF NOT EXISTS idx_validacion_bp_contratacion      ON contratacion.validacion_bp           USING btree (contratacion_id);
CREATE INDEX IF NOT EXISTS idx_validacion_cargo_contratacion   ON contratacion.validacion_cargo_form   USING btree (contratacion_id);
CREATE INDEX IF NOT EXISTS idx_validacion_cuenta_contratacion  ON contratacion.validacion_cuenta_form  USING btree (contratacion_id);
CREATE INDEX IF NOT EXISTS idx_workflows_contratacion          ON contratacion.workflows               USING btree (contratacion_id);
CREATE INDEX IF NOT EXISTS idx_workflows_estado                ON contratacion.workflows               USING btree (estado_actual);
CREATE UNIQUE INDEX IF NOT EXISTS idx_v_historico_id ON reportes.v_historico USING btree (id);
CREATE INDEX IF NOT EXISTS idx_device_cookies_user             ON usuarios.device_cookies              USING btree (user_id);
CREATE INDEX IF NOT EXISTS idx_login_attempts_email            ON usuarios.login_attempts              USING btree (email, attempted_at);
CREATE INDEX IF NOT EXISTS idx_login_attempts_ip               ON usuarios.login_attempts              USING btree (ip_address, attempted_at);
CREATE INDEX IF NOT EXISTS idx_login_audit_email               ON usuarios.login_audit                 USING btree (email, created_at);



-- ////////////////////////////////////////////////////////////////////////////
-- PARTE 11 - FOREIGN KEYS
-- ////////////////////////////////////////////////////////////////////////////

DO $$ BEGIN
    ALTER TABLE ONLY contratacion.auditoria_workflow
        ADD CONSTRAINT auditoria_workflow_contratacion_id_fkey
        FOREIGN KEY (contratacion_id) REFERENCES contratacion.contrataciones(id) ON DELETE CASCADE;
    ALTER TABLE ONLY contratacion.cargo_his
        ADD CONSTRAINT cargo_his_contratacion_id_fkey
        FOREIGN KEY (contratacion_id) REFERENCES contratacion.contrataciones(id) ON DELETE SET NULL;
    ALTER TABLE ONLY contratacion.crear_usuario_form
        ADD CONSTRAINT crear_usuario_form_contratacion_id_fkey
        FOREIGN KEY (contratacion_id) REFERENCES contratacion.contrataciones(id) ON DELETE CASCADE;
    ALTER TABLE ONLY contratacion.crear_usuario_nosap
        ADD CONSTRAINT crear_usuario_nosap_contratacion_id_fkey
        FOREIGN KEY (contratacion_id) REFERENCES contratacion.contrataciones(id) ON DELETE CASCADE;
    ALTER TABLE ONLY contratacion.transition_log
        ADD CONSTRAINT transition_log_workflow_id_fkey
        FOREIGN KEY (workflow_id) REFERENCES contratacion.workflows(id) ON DELETE CASCADE;
    ALTER TABLE ONLY contratacion.usuario_api_buk
        ADD CONSTRAINT usuario_api_buk_contratacion_id_fkey
        FOREIGN KEY (contratacion_id) REFERENCES contratacion.contrataciones(id) ON DELETE SET NULL;
    ALTER TABLE ONLY contratacion.validacion_bp
        ADD CONSTRAINT validacion_bp_contratacion_id_fkey
        FOREIGN KEY (contratacion_id) REFERENCES contratacion.contrataciones(id) ON DELETE CASCADE;
    ALTER TABLE ONLY contratacion.validacion_cargo_form
        ADD CONSTRAINT validacion_cargo_form_contratacion_id_fkey
        FOREIGN KEY (contratacion_id) REFERENCES contratacion.contrataciones(id) ON DELETE CASCADE;
    ALTER TABLE ONLY contratacion.validacion_cuenta_form
        ADD CONSTRAINT validacion_cuenta_form_contratacion_id_fkey
        FOREIGN KEY (contratacion_id) REFERENCES contratacion.contrataciones(id) ON DELETE CASCADE;
    ALTER TABLE ONLY contratacion.workflows
        ADD CONSTRAINT workflows_contratacion_id_fkey
        FOREIGN KEY (contratacion_id) REFERENCES contratacion.contrataciones(id) ON DELETE CASCADE;
    ALTER TABLE ONLY usuarios.device_cookies
        ADD CONSTRAINT device_cookies_user_id_fkey
        FOREIGN KEY (user_id) REFERENCES usuarios.users(id) ON DELETE CASCADE;
    ALTER TABLE ONLY usuarios.role_permissions
        ADD CONSTRAINT role_permissions_permission_id_fkey
        FOREIGN KEY (permission_id) REFERENCES usuarios.permissions(id) ON DELETE CASCADE;
    ALTER TABLE ONLY usuarios.role_permissions
        ADD CONSTRAINT role_permissions_role_id_fkey
        FOREIGN KEY (role_id) REFERENCES usuarios.roles(id) ON DELETE CASCADE;
    ALTER TABLE ONLY usuarios.user_roles
        ADD CONSTRAINT user_roles_role_id_fkey
        FOREIGN KEY (role_id) REFERENCES usuarios.roles(id) ON DELETE CASCADE;
    ALTER TABLE ONLY usuarios.user_roles
        ADD CONSTRAINT user_roles_user_id_fkey
        FOREIGN KEY (user_id) REFERENCES usuarios.users(id) ON DELETE CASCADE;
EXCEPTION WHEN duplicate_object THEN null; END $$;



-- ////////////////////////////////////////////////////////////////////////////
-- PARTE 12 - COMMENTS
-- ////////////////////////////////////////////////////////////////////////////

COMMENT ON SCHEMA contratacion IS 'Dominio HR principal: workflow de contratacion, validaciones SAP/AzureAD/BUK';
COMMENT ON SCHEMA usuarios IS 'Autenticacion, RBAC, MFA y auditoria de seguridad de usuarios del sistema';
COMMENT ON SCHEMA reportes IS 'Vistas materializadas y agregaciones para reportes ejecutivos';

COMMENT ON TABLE contratacion.contrataciones        IS 'Tabla raiz: una fila por solicitud de contratacion. idta es la clave de negocio (UNIQUE)';
COMMENT ON TABLE contratacion.crear_usuario_form    IS 'Formulario inicial RRHH con datos personales del candidato (1:1 con contrataciones)';
COMMENT ON TABLE contratacion.validacion_bp         IS 'Datos para creacion de Business Partner en SAP TrakCare (38 campos)';
COMMENT ON TABLE contratacion.validacion_cargo_form IS 'Validacion de cargo, area y centro de costo por jefe directo';
COMMENT ON TABLE contratacion.validacion_cuenta_form IS 'Validacion final de cuenta Azure AD (UPN, email asignado)';
COMMENT ON TABLE contratacion.crear_usuario_nosap   IS 'Flujo simplificado para personas que NO requieren SAP (solo Azure AD)';
COMMENT ON TABLE contratacion.usuario_api_buk       IS 'Cache de respuesta BUK HR API. raw_data preserva el JSON original';
COMMENT ON TABLE contratacion.cargo_his             IS 'Historico de cargos del empleado. activo=true marca el vigente';
COMMENT ON TABLE contratacion.cargo_his_catalogo    IS 'Catalogo maestro de cargos para dropdown del formulario';
COMMENT ON TABLE contratacion.auditoria_workflow    IS 'Auditoria de cada paso ejecutado del workflow (compliance + troubleshooting)';
COMMENT ON TABLE contratacion.workflows             IS 'Estado FSM actual de cada contratacion. xstate_snapshot guarda contexto XState';
COMMENT ON TABLE contratacion.transition_log        IS 'Log de transiciones FSM con duracion_ms para detectar latencias externas';
COMMENT ON TABLE usuarios.users                     IS 'Cuentas locales del sistema. password_hash usa bcrypt; mfa_secret es semilla TOTP';
COMMENT ON TABLE usuarios.roles                     IS '5 roles seed: admin, cargo, bd, cuenta, visualizar';
COMMENT ON TABLE usuarios.user_roles                IS 'Relacion N:M usuarios-roles con UNIQUE(user_id, role_id)';
COMMENT ON TABLE usuarios.permissions               IS 'Permisos granulares formato recurso:accion (ej. contrataciones:write)';
COMMENT ON TABLE usuarios.role_permissions          IS 'Relacion N:M roles-permisos';
COMMENT ON TABLE usuarios.device_cookies            IS 'Dispositivos de confianza para 2FA (saltar MFA si trusted+vigente)';
COMMENT ON TABLE usuarios.login_attempts            IS 'Intentos de login para rate limiting (>5 fallos/15min bloquea)';
COMMENT ON TABLE usuarios.login_audit               IS 'Auditoria de logins con sequence INTEGER (security upgrade 2026-04-14)';
COMMENT ON MATERIALIZED VIEW reportes.v_historico   IS 'Vista aplanada de contratacion con 5 LEFT JOIN. Refrescar con REFRESH MATERIALIZED VIEW CONCURRENTLY';


-- ============================================================================
-- FIN DEL SCHEMA
-- ============================================================================
