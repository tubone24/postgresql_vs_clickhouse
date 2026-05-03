# PostgreSQL vs ClickHouse — ストレージ構造比較（Langfuse スキーマ）

Docker Compose で PostgreSQL と ClickHouse を起動し、Langfuse の `traces` / `observations` テーブル相当の
データ（traces 1,000件 + observations 2,000件）を投入して、それぞれのディスク上のファイル構造・バイナリを比較するための環境です。

## 起動 & データ投入

```bash
# 初回起動（スキーマ作成 + データ投入まで自動実行）
docker compose up -d

# ログを追いかけて完了を確認
docker compose logs -f
```

> **注意**: `data/` ディレクトリにデータが残っている状態で起動すると
> `docker-entrypoint-initdb.d/` のスクリプトはスキップされます。
> リセットしたい場合は以下を実行してください。
>
> ```bash
> docker compose down
> rm -rf data/postgres data/clickhouse
> docker compose up -d
> ```

## 件数確認

```bash
# PostgreSQL
docker exec pg_storage_demo psql -U demo -d demodb \
  -c "SELECT 'traces' AS tbl, count(*) FROM traces UNION ALL SELECT 'observations', count(*) FROM observations;"

# ClickHouse
docker exec ch_storage_demo clickhouse-client --user demo --password demo \
  --query "SELECT 'traces', count() FROM demodb.traces UNION ALL SELECT 'observations', count() FROM demodb.observations"
```

---

## ディスク上のファイル構造

### PostgreSQL（行指向ヒープ）

```
data/postgres/
└── base/
    └── <dboid>/
        ├── <relfilenode>       ← traces テーブルの実体（8KB ページ連続）
        ├── <relfilenode>       ← observations テーブルの実体
        └── <relfilenode>_fsm  ← Free Space Map
```

```bash
# OID と relfilenode を確認
docker exec pg_storage_demo psql -U demo -d demodb -c "
  SELECT relname, pg_relation_filepath(oid)
  FROM pg_class
  WHERE relname IN ('traces','observations');"

# バイナリを覗く（行ヘッダ + 各列が連続して並ぶ構造）
hexdump -C data/postgres/base/<dboid>/<relfilenode> | head -100
```

### ClickHouse（MergeTree 列指向）

`data/demodb/<table>` はシンボリックリンクで、実体は `store/<3文字hash>/<uuid>/` にあります。

```
data/clickhouse/
├── data/demodb/
│   ├── traces       → (symlink) → /var/lib/clickhouse/store/b8b/b8b3de0b-.../
│   └── observations → (symlink) → /var/lib/clickhouse/store/8c5/8c55490d-.../
└── store/
    └── b8b/
        └── b8b3de0b-eead-4d0f-b9bc-6cd8b7c8d161/   ← traces テーブル
            ├── 202602_2_2_0/                          ← 月ごとパーティション
            │   ├── id.bin                             ← id 列データ
            │   ├── project_id.bin                     ← 文字列列
            │   ├── name.bin
            │   ├── input.bin                          ← ZSTD(3) 圧縮
            │   ├── output.bin
            │   ├── user_id.bin
            │   ├── user_id.null.bin                   ← Nullable のNULLビットマップ
            │   ├── tags.bin
            │   ├── tags.size0.bin                     ← Array の要素数
            │   ├── metadata%2Ekeys.bin                ← Map キー列
            │   ├── metadata%2Ekeys.dict.bin           ← LowCardinality 辞書
            │   ├── *.cmrk3                            ← マークファイル
            │   ├── primary.cidx                       ← スパースインデックス
            │   └── columns.txt                        ← 列一覧
            └── 202603_1_1_0/
```

```bash
# パートフォルダを月ごとに一覧
find data/clickhouse/store -name 'columns.txt' | sort

# 全列ファイルのサイズ比較（LowCardinality vs String の差が見える）
find data/clickhouse/store -path '*b8b3de0b*' -name '*.bin' \
  -exec ls -lh {} \; 2>/dev/null | awk '{print $5, $9}' | sort -h

# project_id.bin のバイナリ（LZ4 圧縮の生バイト）
find data/clickhouse/store -name 'project_id.bin' | head -1 | \
  xargs -I{} hexdump -C {} | head -40

# input.bin は ZSTD(3) 圧縮 → 先頭 4 バイトが FD 2F B5 28（ZSTD マジック）
find data/clickhouse/store -name 'input.bin' | head -1 | \
  xargs -I{} hexdump -C {} | head -5

# LowCardinality 辞書の中身（project_id の実値が少数しかないのが分かる）
find data/clickhouse/store -name 'metadata%2Ekeys.dict.bin' | head -1 | \
  xargs -I{} hexdump -C {} | head -20
```

---

## テーブル定義（論理スキーマ）

Langfuse の `traces` / `observations` に対応するスキーマを採用。

| テーブル | 件数 | 主な列 |
|----------|------|--------|
| `traces` | 1,000 | id, timestamp, name, project_id, user_id, tags[], input, output |
| `observations` | 2,000 | id, trace_id, project_id, type, level, provided_model_name, usage_details, cost_details |

データは過去90日間にランダム分散（ClickHouseで3ヶ月分のパーティションが生成される）。

---

## ClickHouse 起動時に権限エラーが出た場合

```bash
sudo chown -R 101:101 data/clickhouse
docker compose restart clickhouse
```
