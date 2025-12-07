
-- ============================================================
-- DWH DDL scripts (PostgreSQL)
-- Staging layer + Core DWH (dimensions and facts)
-- ============================================================

-- ============================
-- 1. STAGING TABLES
-- ============================

CREATE TABLE IF NOT EXISTS stg_users (
    user_id         BIGINT,
    phone           TEXT,
    email           TEXT,
    created_at      TIMESTAMP,
    status          TEXT,
    src_system      TEXT,
    load_ts         TIMESTAMP NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS stg_vehicles (
    vehicle_id      BIGINT,
    vehicle_number  TEXT,
    vehicle_type    TEXT,
    capacity        INTEGER,
    src_system      TEXT,
    load_ts         TIMESTAMP NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS stg_routes (
    route_id        BIGINT,
    route_code      TEXT,
    name            TEXT,
    transport_type  TEXT,
    base_price      NUMERIC(10,2),
    distance_km     NUMERIC(10,3),
    active_flag     BOOLEAN,
    src_system      TEXT,
    load_ts         TIMESTAMP NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS stg_stops (
    stop_id         BIGINT,
    stop_code       TEXT,
    name            TEXT,
    lat             NUMERIC(9,6),
    lon             NUMERIC(9,6),
    city            TEXT,
    src_system      TEXT,
    load_ts         TIMESTAMP NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS stg_route_stops (
    route_id                    BIGINT,
    stop_id                     BIGINT,
    sequence_num                INTEGER,
    planned_arrival_offset_sec  INTEGER,
    src_system                  TEXT,
    load_ts                     TIMESTAMP NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS stg_trips (
    trip_id             BIGINT,
    user_id             BIGINT,
    vehicle_id          BIGINT,
    route_id            BIGINT,
    start_stop_id       BIGINT,
    end_stop_id         BIGINT,
    planned_start_ts    TIMESTAMP,
    actual_start_ts     TIMESTAMP,
    actual_end_ts       TIMESTAMP,
    status              TEXT,
    distance_km         NUMERIC(10,3),
    src_system          TEXT,
    load_ts             TIMESTAMP NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS stg_payments (
    payment_id          BIGINT,
    trip_id             BIGINT,
    user_id             BIGINT,
    amount              NUMERIC(10,2),
    currency            TEXT,
    payment_method      TEXT,
    payment_status      TEXT,
    payment_ts          TIMESTAMP,
    src_system          TEXT,
    load_ts             TIMESTAMP NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS stg_vehicle_position_events (
    event_id            BIGINT,
    vehicle_id          BIGINT,
    route_id            BIGINT,
    lat                 NUMERIC(9,6),
    lon                 NUMERIC(9,6),
    speed               NUMERIC(10,3),
    direction           NUMERIC(10,3),
    event_ts            TIMESTAMP,
    source              TEXT,
    src_system          TEXT,
    load_ts             TIMESTAMP NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS stg_trip_events (
    event_id            BIGINT,
    trip_id             BIGINT,
    user_id             BIGINT,
    route_id            BIGINT,
    event_type          TEXT,
    event_ts            TIMESTAMP,
    src_system          TEXT,
    load_ts             TIMESTAMP NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS stg_payment_events (
    event_id            BIGINT,
    payment_id          BIGINT,
    trip_id             BIGINT,
    user_id             BIGINT,
    amount              NUMERIC(10,2),
    currency            TEXT,
    payment_method      TEXT,
    status              TEXT,
    payment_ts          TIMESTAMP,
    src_system          TEXT,
    load_ts             TIMESTAMP NOT NULL DEFAULT now()
);

-- ============================
-- 2. CORE DWH DIMENSIONS
-- ============================

CREATE TABLE IF NOT EXISTS dim_date (
    date_sk         INTEGER PRIMARY KEY,
    date_actual     DATE NOT NULL,
    year            INTEGER,
    month           INTEGER,
    day             INTEGER,
    week_of_year    INTEGER,
    is_weekend      BOOLEAN,
    is_holiday      BOOLEAN
);

CREATE UNIQUE INDEX IF NOT EXISTS uq_dim_date_actual
    ON dim_date(date_actual);

CREATE TABLE IF NOT EXISTS dim_time (
    time_sk         INTEGER PRIMARY KEY,
    hour            INTEGER NOT NULL,
    minute          INTEGER NOT NULL,
    second          INTEGER NOT NULL,
    time_bucket_5min TEXT,
    part_of_day     TEXT
);

CREATE TABLE IF NOT EXISTS dim_user (
    user_sk         BIGSERIAL PRIMARY KEY,
    user_id         BIGINT NOT NULL,
    registration_date_sk INTEGER,
    user_segment    TEXT,
    status          TEXT,
    CONSTRAINT uq_dim_user UNIQUE (user_id)
);

CREATE TABLE IF NOT EXISTS dim_vehicle (
    vehicle_sk      BIGSERIAL PRIMARY KEY,
    vehicle_id      BIGINT NOT NULL,
    vehicle_number  TEXT,
    vehicle_type    TEXT,
    capacity        INTEGER,
    CONSTRAINT uq_dim_vehicle UNIQUE (vehicle_id)
);

CREATE TABLE IF NOT EXISTS dim_stop (
    stop_sk         BIGSERIAL PRIMARY KEY,
    stop_id         BIGINT NOT NULL,
    stop_code       TEXT,
    name            TEXT,
    lat             NUMERIC(9,6),
    lon             NUMERIC(9,6),
    city            TEXT,
    CONSTRAINT uq_dim_stop UNIQUE (stop_id)
);

CREATE TABLE IF NOT EXISTS dim_payment_method (
    payment_method_sk    SMALLSERIAL PRIMARY KEY,
    payment_method_code  TEXT NOT NULL,
    payment_provider     TEXT,
    CONSTRAINT uq_dim_payment_method UNIQUE (payment_method_code)
);

CREATE TABLE IF NOT EXISTS dim_route (
    route_sk        BIGSERIAL PRIMARY KEY,
    route_id        BIGINT NOT NULL,
    route_code      TEXT,
    name            TEXT,
    transport_type  TEXT,
    base_price      NUMERIC(10,2),
    distance_km     NUMERIC(10,3),
    peak_hours_surcharge NUMERIC(5,2),
    schema_version  INTEGER,
    valid_from      TIMESTAMP NOT NULL,
    valid_to        TIMESTAMP NOT NULL,
    is_current      BOOLEAN NOT NULL,
    CONSTRAINT uq_dim_route_scd UNIQUE (route_id, valid_from)
);

CREATE INDEX IF NOT EXISTS idx_dim_route_bk
    ON dim_route(route_id);

CREATE INDEX IF NOT EXISTS idx_dim_route_validity
    ON dim_route(route_id, valid_from, valid_to);

-- ============================
-- 3. CORE DWH FACTS
-- ============================

CREATE TABLE IF NOT EXISTS f_trip (
    trip_id             BIGINT PRIMARY KEY,
    date_sk             INTEGER NOT NULL,
    user_sk             BIGINT NOT NULL,
    vehicle_sk          BIGINT NOT NULL,
    route_sk            BIGINT NOT NULL,
    start_stop_sk       BIGINT,
    end_stop_sk         BIGINT,
    planned_duration_sec    INTEGER,
    actual_duration_sec     INTEGER,
    delay_sec               INTEGER,
    distance_km             NUMERIC(10,3),
    trip_status             TEXT,
    CONSTRAINT fk_f_trip_date
        FOREIGN KEY (date_sk) REFERENCES dim_date(date_sk),
    CONSTRAINT fk_f_trip_user
        FOREIGN KEY (user_sk) REFERENCES dim_user(user_sk),
    CONSTRAINT fk_f_trip_vehicle
        FOREIGN KEY (vehicle_sk) REFERENCES dim_vehicle(vehicle_sk),
    CONSTRAINT fk_f_trip_route
        FOREIGN KEY (route_sk) REFERENCES dim_route(route_sk),
    CONSTRAINT fk_f_trip_start_stop
        FOREIGN KEY (start_stop_sk) REFERENCES dim_stop(stop_sk),
    CONSTRAINT fk_f_trip_end_stop
        FOREIGN KEY (end_stop_sk) REFERENCES dim_stop(stop_sk)
);

CREATE INDEX IF NOT EXISTS idx_f_trip_date
    ON f_trip(date_sk);

CREATE INDEX IF NOT EXISTS idx_f_trip_route
    ON f_trip(route_sk);

CREATE INDEX IF NOT EXISTS idx_f_trip_user
    ON f_trip(user_sk);

CREATE TABLE IF NOT EXISTS f_payment (
    payment_id          BIGINT PRIMARY KEY,
    date_sk             INTEGER NOT NULL,
    user_sk             BIGINT NOT NULL,
    route_sk            BIGINT,
    payment_method_sk   SMALLINT NOT NULL,
    amount              NUMERIC(10,2),
    commission_amount   NUMERIC(10,2),
    is_refunded         BOOLEAN,
    CONSTRAINT fk_f_payment_date
        FOREIGN KEY (date_sk) REFERENCES dim_date(date_sk),
    CONSTRAINT fk_f_payment_user
        FOREIGN KEY (user_sk) REFERENCES dim_user(user_sk),
    CONSTRAINT fk_f_payment_route
        FOREIGN KEY (route_sk) REFERENCES dim_route(route_sk),
    CONSTRAINT fk_f_payment_method
        FOREIGN KEY (payment_method_sk) REFERENCES dim_payment_method(payment_method_sk)
);

CREATE INDEX IF NOT EXISTS idx_f_payment_date
    ON f_payment(date_sk);

CREATE INDEX IF NOT EXISTS idx_f_payment_route
    ON f_payment(route_sk);

CREATE INDEX IF NOT EXISTS idx_f_payment_user
    ON f_payment(user_sk);

CREATE TABLE IF NOT EXISTS f_vehicle_position_agg (
    date_sk             INTEGER NOT NULL,
    time_sk             INTEGER NOT NULL,
    vehicle_sk          BIGINT NOT NULL,
    route_sk            BIGINT,
    avg_speed           NUMERIC(10,3),
    max_speed           NUMERIC(10,3),
    gps_points_cnt      INTEGER,
    avg_delay_sec       INTEGER,
    PRIMARY KEY (date_sk, time_sk, vehicle_sk),
    CONSTRAINT fk_f_pos_date
        FOREIGN KEY (date_sk) REFERENCES dim_date(date_sk),
    CONSTRAINT fk_f_pos_time
        FOREIGN KEY (time_sk) REFERENCES dim_time(time_sk),
    CONSTRAINT fk_f_pos_vehicle
        FOREIGN KEY (vehicle_sk) REFERENCES dim_vehicle(vehicle_sk),
    CONSTRAINT fk_f_pos_route
        FOREIGN KEY (route_sk) REFERENCES dim_route(route_sk)
);

CREATE INDEX IF NOT EXISTS idx_f_pos_route
    ON f_vehicle_position_agg(route_sk);
