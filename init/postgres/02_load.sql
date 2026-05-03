-- traces: 1000件（過去3ヶ月分散）
INSERT INTO traces (
    id, timestamp, name, user_id, metadata, release, version,
    project_id, public, bookmarked, tags,
    input, output, session_id,
    created_at, updated_at, event_ts, is_deleted
)
SELECT
    'tr-' || lpad(i::TEXT, 6, '0')                                                          AS id,
    now() - (random() * INTERVAL '90 days')                                                  AS timestamp,
    (ARRAY['chat','completion','embedding','rag-pipeline','agent-loop'])[ceil(random()*5)]   AS name,
    CASE WHEN random() > 0.3 THEN 'user-' || floor(random()*200+1)::TEXT ELSE NULL END       AS user_id,
    jsonb_build_object(
        'env',    (ARRAY['prod','dev','staging'])[ceil(random()*3)],
        'region', (ARRAY['us-east-1','ap-northeast-1','eu-west-1'])[ceil(random()*3)]
    )                                                                                         AS metadata,
    CASE WHEN random() > 0.5 THEN 'v' || floor(random()*5+1)::TEXT ELSE NULL END             AS release,
    CASE WHEN random() > 0.5 THEN '1.' || floor(random()*10)::TEXT ELSE NULL END             AS version,
    (ARRAY['proj_alpha','proj_beta','proj_gamma','proj_delta','proj_epsilon'])[ceil(random()*5)] AS project_id,
    random() > 0.85                                                                           AS public,
    random() > 0.92                                                                           AS bookmarked,
    CASE WHEN random() > 0.4 THEN ARRAY['llm', (ARRAY['chat','rag','agent','eval'])[ceil(random()*4)]] ELSE '{}' END AS tags,
    'Human: ' || md5(i::TEXT || 'input')                                                      AS input,
    'AI: '    || md5(i::TEXT || 'output')                                                     AS output,
    CASE WHEN random() > 0.5 THEN 'sess-' || floor(random()*100+1)::TEXT ELSE NULL END       AS session_id,
    now() - (random() * INTERVAL '90 days')                                                   AS created_at,
    now() - (random() * INTERVAL '90 days')                                                   AS updated_at,
    now() - (random() * INTERVAL '90 days')                                                   AS event_ts,
    0
FROM generate_series(1, 1000) AS g(i);

-- observations: 2000件（traces 1件につき2件）
INSERT INTO observations (
    id, trace_id, project_id, type,
    parent_observation_id, start_time, end_time,
    name, metadata, level, status_message, version,
    input, output,
    provided_model_name, internal_model_id, model_parameters,
    provided_usage_details, usage_details,
    provided_cost_details, cost_details, total_cost,
    completion_start_time,
    prompt_id, prompt_name, prompt_version,
    created_at, updated_at, event_ts, is_deleted, environment
)
SELECT
    'ob-' || lpad(i::TEXT, 6, '0')                                                          AS id,
    'tr-' || lpad(((i+1)/2)::TEXT, 6, '0')                                                  AS trace_id,
    t.project_id,
    (ARRAY['GENERATION','SPAN','EVENT'])[ceil(random()*3)]                                   AS type,
    NULL                                                                                      AS parent_observation_id,
    t.timestamp + (random() * INTERVAL '30 seconds')                                         AS start_time,
    t.timestamp + (random() * INTERVAL '30 seconds') + (random() * INTERVAL '10 seconds')    AS end_time,
    (ARRAY['gpt-4o','claude-3-5-sonnet','gemini-1.5-pro','llama-3-70b'])[ceil(random()*4)] || '_call' AS name,
    jsonb_build_object('tokens_per_sec', floor(random()*150+20))                             AS metadata,
    (ARRAY['DEFAULT','DEBUG','WARNING','ERROR'])[ceil(random()*4)]                           AS level,
    NULL                                                                                      AS status_message,
    '1.0'                                                                                     AS version,
    'System: You are a helpful assistant.\nHuman: ' || md5(i::TEXT || 'obs_in')              AS input,
    'AI: ' || md5(i::TEXT || 'obs_out')                                                      AS output,
    (ARRAY['gpt-4o','claude-3-5-sonnet-20241022','gemini-1.5-pro-002','llama-3-70b-instruct'])[ceil(random()*4)] AS provided_model_name,
    'model-' || floor(random()*10+1)::TEXT                                                   AS internal_model_id,
    '{"temperature":0.7,"max_tokens":1024}'                                                  AS model_parameters,
    jsonb_build_object('input', floor(random()*800+100), 'output', floor(random()*400+50))  AS provided_usage_details,
    jsonb_build_object('input', floor(random()*800+100), 'output', floor(random()*400+50))  AS usage_details,
    jsonb_build_object('input', round((random()*0.008)::NUMERIC,8), 'output', round((random()*0.024)::NUMERIC,8)) AS provided_cost_details,
    jsonb_build_object('input', round((random()*0.008)::NUMERIC,8), 'output', round((random()*0.024)::NUMERIC,8), 'total', round((random()*0.032)::NUMERIC,8)) AS cost_details,
    round((random()*0.032)::NUMERIC, 12)                                                     AS total_cost,
    t.timestamp + (random() * INTERVAL '30 seconds') + INTERVAL '1 second'                  AS completion_start_time,
    CASE WHEN random() > 0.6 THEN 'prompt-' || floor(random()*30+1)::TEXT ELSE NULL END     AS prompt_id,
    CASE WHEN random() > 0.6 THEN (ARRAY['qa-template','rag-template','chat-template'])[ceil(random()*3)] ELSE NULL END AS prompt_name,
    CASE WHEN random() > 0.6 THEN floor(random()*5+1)::INT ELSE NULL END                    AS prompt_version,
    t.created_at,
    t.updated_at,
    t.event_ts,
    0,
    (ARRAY['default','production','development','staging'])[ceil(random()*4)]               AS environment
FROM generate_series(1, 2000) AS g(i)
JOIN traces t ON t.id = 'tr-' || lpad(((i+1)/2)::TEXT, 6, '0');
