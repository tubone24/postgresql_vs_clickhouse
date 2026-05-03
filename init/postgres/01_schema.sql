CREATE TABLE IF NOT EXISTS traces (
    id                TEXT         PRIMARY KEY,
    timestamp         TIMESTAMPTZ  NOT NULL,
    name              TEXT         NOT NULL,
    user_id           TEXT,
    metadata          JSONB        NOT NULL DEFAULT '{}',
    release           TEXT,
    version           TEXT,
    project_id        TEXT         NOT NULL,
    public            BOOLEAN      NOT NULL DEFAULT false,
    bookmarked        BOOLEAN      NOT NULL DEFAULT false,
    tags              TEXT[]       NOT NULL DEFAULT '{}',
    input             TEXT,
    output            TEXT,
    session_id        TEXT,
    created_at        TIMESTAMPTZ  NOT NULL DEFAULT now(),
    updated_at        TIMESTAMPTZ  NOT NULL DEFAULT now(),
    event_ts          TIMESTAMPTZ  NOT NULL,
    is_deleted        SMALLINT     NOT NULL DEFAULT 0
);

CREATE INDEX IF NOT EXISTS idx_traces_project_ts ON traces (project_id, timestamp);
CREATE INDEX IF NOT EXISTS idx_traces_user_id    ON traces (user_id);
CREATE INDEX IF NOT EXISTS idx_traces_session_id ON traces (session_id);

CREATE TABLE IF NOT EXISTS observations (
    id                      TEXT           PRIMARY KEY,
    trace_id                TEXT           NOT NULL,
    project_id              TEXT           NOT NULL,
    type                    TEXT           NOT NULL,
    parent_observation_id   TEXT,
    start_time              TIMESTAMPTZ    NOT NULL,
    end_time                TIMESTAMPTZ,
    name                    TEXT           NOT NULL,
    metadata                JSONB          NOT NULL DEFAULT '{}',
    level                   TEXT           NOT NULL DEFAULT 'DEFAULT',
    status_message          TEXT,
    version                 TEXT,
    input                   TEXT,
    output                  TEXT,
    provided_model_name     TEXT,
    internal_model_id       TEXT,
    model_parameters        TEXT,
    provided_usage_details  JSONB          NOT NULL DEFAULT '{}',
    usage_details           JSONB          NOT NULL DEFAULT '{}',
    provided_cost_details   JSONB          NOT NULL DEFAULT '{}',
    cost_details            JSONB          NOT NULL DEFAULT '{}',
    total_cost              NUMERIC(18,12),
    completion_start_time   TIMESTAMPTZ,
    prompt_id               TEXT,
    prompt_name             TEXT,
    prompt_version          INTEGER,
    created_at              TIMESTAMPTZ    NOT NULL DEFAULT now(),
    updated_at              TIMESTAMPTZ    NOT NULL DEFAULT now(),
    event_ts                TIMESTAMPTZ    NOT NULL,
    is_deleted              SMALLINT       NOT NULL DEFAULT 0,
    environment             TEXT           NOT NULL DEFAULT 'default'
);

CREATE INDEX IF NOT EXISTS idx_obs_project_type_ts ON observations (project_id, type, start_time);
CREATE INDEX IF NOT EXISTS idx_obs_trace_id        ON observations (trace_id);
