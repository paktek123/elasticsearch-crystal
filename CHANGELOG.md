# Changelog

All notable changes to this project are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## [Unreleased]

### Added
- Failed requests are now retried on the next node, **by default up to 3 times** (Elasticsearch 7.x, 8.x and 9.x): GET, HEAD, PUT and DELETE after a connection error or a 429, 502, 503 or 504; POST only when the connection could not be opened. `watcher.execute_watch`, `slm.execute_lifecycle`, `enrich.execute_policy` and `security.create_service_token` are treated like POST, and `perform_request` accepts `retry: false` for the same. Settings `:max_retries` (0 restores the previous behaviour), `:retry_on_status` and `:retry_on_timeout` (default `false`). (#278)
- `esql.put_dataset`, `get_dataset`, `delete_dataset`, `put_data_source`, `get_data_source` and `delete_data_source` for querying external data with ES|QL (Elasticsearch 9.5+, experimental). Data source request and response bodies are redacted from `trace` logs. (#143)
- `Helpers::BulkIndexer` accepts `concurrency` (default 1) to have up to that many `_bulk` requests in flight in `run` and `consume`. Above 1, chunks may be applied out of order. (#304)
- `fleet` namespace with `fleet.global_checkpoints` (Elasticsearch 7.13+), and `fleet.search` and `fleet.msearch` (7.16+, experimental). (#139)
- `prometheus` namespace with `prometheus.query`, `query_range`, `series`, `labels` and `label_values` (Elasticsearch 9.4+), and `metadata` and `status_buildinfo` (9.5+), all technical preview. `query`, `query_range`, `series` and `labels` send a form-encoded POST when given a `:body` (9.5+, authenticated TLS only). Array values of parameters ending in `[]`, such as `match[]`, are sent as repeated parameters. (#138)
- User profile APIs: `security.activate_user_profile`, `get_user_profile`, `update_user_profile_data`, `suggest_user_profiles`, `enable_user_profile` and `disable_user_profile` (Elasticsearch 8.2+ and 9.x), and `has_privileges_user_profile` (8.3+). `suggest_user_profiles` and `has_privileges_user_profile` need a Standard or higher license before 9.4. (#129)
- `streams` namespace with `streams.logs_enable`, `logs_disable` and `status` (Elasticsearch 9.1+, experimental; 9.1.x releases need the `logs_stream` feature flag). `:name` is `logs.otel` or `logs.ecs` on 9.4+, `logs` before that. (#128)
- `connector` namespace with `connector.put`, `post`, `get`, `list`, `delete`, `check_in` and `last_sync` (Elasticsearch 8.12+; beta, `check_in` and `last_sync` experimental). The `hard` and `include_deleted` params need 9.0+; on 8.x `delete` is always permanent. (#119)
- `Elasticsearch::Helpers::VectorStore` with `add_texts`, `search` and `delete`, the `EmbeddingService` interface, and the `DenseVectorStrategy` (kNN, optional hybrid search with RRF, which needs a paid or trial license and Elasticsearch 8.16+) and `BM25Strategy` strategies. (#118)
- `Elasticsearch::DSL`, a first Query DSL builder: `DSL::Search`, query helpers (`DSL::Q`, combined with `&`, `|` and `~`) and aggregation helpers (`DSL::A`). `client.search` accepts a `DSL::Search` as `:body`. (#117)
- `dangling_indices` namespace with `dangling_indices.list_dangling_indices`, `import_dangling_index` and `delete_dangling_index` (Elasticsearch 7.9+); the last two require `:accept_data_loss => true`. Also `indices.resolve_cluster` (Elasticsearch 8.13+). (#102)
- `logstash` namespace with `logstash.put_pipeline`, `get_pipeline` and `delete_pipeline` (Elasticsearch 7.12+), and `ssl` namespace with `ssl.certificates`. Logstash request and response bodies are redacted in trace logs. (#114)
- `Elasticsearch::ESQL` query builder for ES|QL (Elasticsearch 8.19 and 9.x), with identifier and string escaping. `esql.query` and `esql.async_query` accept it, or a `String`, as `:query`. (#116)
- `Elasticsearch::Helpers.reindex` copies documents between indices, or into another cluster with `target_client`, using a scroll and the bulk helper, keeping `_id` and routing (Elasticsearch 7.x, 8.x and 9.x). Vector fields are copied also from 9.2+, which leaves them out of `_source` by default; `semantic_text` embeddings are not, so the target runs inference again. `Helpers.scan` accepts `_source`, and `Helpers::BulkAction` accepts `routing`. (#115)
- `autoscaling` namespace with `autoscaling.put_autoscaling_policy`, `get_autoscaling_policy`, `delete_autoscaling_policy` and `get_autoscaling_capacity` (Elasticsearch 7.11+). Designed for use by Elastic Cloud, ECE and ECK; needs a trial or Enterprise license. (#127)
- `security.get_token` and `invalidate_token`; `security.get_service_accounts`, `create_service_token`, `delete_service_token`, `get_service_credentials` and `clear_cached_service_tokens` (service accounts need Elasticsearch 7.13+); `security.create_cross_cluster_api_key` and `update_cross_cluster_api_key` (8.10+). (#106)
- `graph` namespace with `graph.explore` (needs a Platinum or trial license), and `text_structure` namespace with `find_structure`, `test_grok_pattern` (Elasticsearch 8.13+), `find_field_structure` and `find_message_structure` (8.15+). (#107)
- `exists_source` (Elasticsearch 7.x, 8.x and 9.x), `cat.circuit_breaker` (Elasticsearch 9.3+), and `nodes.get_repositories_metering_info` and `nodes.clear_repositories_metering_archive` (Elasticsearch 7.16+, experimental). (#124)
- `searchable_snapshots` namespace with `searchable_snapshots.mount`, `stats`, `cache_stats` and `clear_cache` (Elasticsearch 8.x and 9.x). Needs an Enterprise or trial license. (#97)
- `rank_eval`, `search_mvt` (returns the binary vector tile as a raw `String`, not parsed), `scripts_painless_execute` (experimental), `get_script_context` and `get_script_languages`. (#82)
- `shutdown` namespace with `shutdown.put_node`, `get_node` and `delete_node` for node shutdown preparation (Elasticsearch 7.13+; operator privileges may be required). (#93)
- `ml.start_trained_model_deployment`, `stop_trained_model_deployment`, `update_trained_model_deployment`, `clear_trained_model_deployment_cache` and `infer_trained_model` (Elasticsearch 8.x and 9.x). Deployments need a trial or platinum license or higher. (#214)
- `:hosts` setting for multiple nodes (Elasticsearch 7.x, 8.x and 9.x): requests rotate round-robin over them, and a node that fails with a connection error or timeout is skipped for a capped exponential backoff (`:dead_node_backoff_factor`, `:max_dead_node_backoff`). (#277)
- `indices.get_data_stream_options`, `put_data_stream_options` and `delete_data_stream_options` (Elasticsearch 8.19+), `indices.get_data_stream_settings` and `put_data_stream_settings` (9.1+), `indices.get_data_stream_mappings` (9.1+) and `put_data_stream_mappings` (9.2+), and `indices.remove_block` (9.1+). (#92)
- `esql.put_view`, `get_view` and `delete_view` for ES|QL views (Elasticsearch 9.4+), and `esql.get_query` and `list_queries` for running queries (Elasticsearch 9.1+, experimental). `put_view` accepts `validate` (9.7+). (#91)
- `watcher` namespace with `watcher.put_watch`, `get_watch`, `delete_watch` and `execute_watch` (Elasticsearch 8.19 and 9.x). Watcher needs a trial or paid license. (#230)
- `ccr` namespace with the follower index APIs `ccr.follow`, `pause_follow`, `resume_follow`, `unfollow`, `follow_info`, `follow_stats` and `forget_follower`. Cross-cluster replication needs a suitable license and a remote cluster. (#229)
- `:server_mode` setting (`:stack` by default, or `:serverless`) for Elastic Cloud Serverless. Serverless mode sends `elastic-api-version: 2023-10-31` and plain JSON/NDJSON media types (`:compatibility_version` is not applied), and turns `:compression` on unless it is set. Other values raise `ArgumentError`. In serverless mode cat APIs return parsed JSON unless `:format => "text"` is passed. (#136)
- `synonyms` namespace with `synonyms.put_synonym`, `get_synonym`, `delete_synonym` and `get_synonyms_sets` (Elasticsearch 8.10+). `put_synonym` accepts `refresh` (9.1+) and `append` (9.5+). (#210)
- `inference.embedding` for dense embedding inference on text or multimodal input (Elasticsearch 9.4+, experimental). (#183)
- `slm` namespace with `slm.put_lifecycle`, `get_lifecycle`, `delete_lifecycle` and `execute_lifecycle` for snapshot lifecycle policies (Elasticsearch 7.4+). (#209)
- `inference.put_region_policy`, `get_region_policy` and `delete_region_policy` (Elasticsearch 9.5+). `put_region_policy` requires a `body` and accepts `force`. (#177)
- `knn_eval` to evaluate the recall and cost of approximate kNN search settings (Elasticsearch 9.6+, experimental; the field must use the `bbq_disk` index type). (#145)
- `search_application` namespace with `put`, `get`, `delete`, `list`, `search` (Elasticsearch 8.8+ and 9.x, beta) and `render_query` (8.9+, experimental). Needs a Platinum or trial license. Behavioral analytics APIs are not included. (#81)
- `query_rules` namespace with `put_ruleset`, `get_ruleset`, `delete_ruleset`, `list_rulesets` (Elasticsearch 8.10+ and 9.x), `put_rule`, `get_rule`, `delete_rule` (8.15+) and `test` (8.16+). Needs an Enterprise or trial license (Platinum before 8.15). (#84)
- `enrich` namespace with `enrich.put_policy`, `get_policy`, `delete_policy`, `execute_policy` and `stats` (Elasticsearch 7.5+). (#79)
- `indices.disk_usage` and `indices.field_usage_stats` (Elasticsearch 7.15+, experimental), `indices.reload_search_analyzers` and `indices.downsample` (8.7+, time series indices). (#70)
- Observability: each request is logged to the `elasticsearch` `Log` source (`debug`: method, path, status, duration; `trace`: bodies, redacted for credential-bearing APIs; headers are never logged), and the `:instrumentation` setting takes an `Elasticsearch::Instrumentation` called before and after each request with the API name, such as `indices.create`. `perform_request` accepts `endpoint:`. (#67)
- `ingest.processor_grok`, `ingest.geo_ip_stats` (Elasticsearch 7.13+) and a `simulate` namespace with `simulate.ingest` (Elasticsearch 8.12+). (#72)
- `cat.component_templates`, `cat.transforms`, `cat.ml_jobs`, `cat.ml_datafeeds`, `cat.ml_data_frame_analytics` and `cat.ml_trained_models` (Elasticsearch 8.x and 9.x). The ML ones need machine learning to be enabled and licensed on the cluster, depending on the API. (#71)
- `security.put_role`, `get_role`, `delete_role`, `put_role_mapping`, `get_role_mapping`, `delete_role_mapping`, `has_privileges`, `get_user_privileges` and `get_builtin_privileges`. `get_role` accepts `include_implicit` (Elasticsearch 9.5+). (#202)
- Native user APIs: `security.put_user`, `get_user`, `delete_user`, `enable_user`, `disable_user` and `change_password` (Elasticsearch 7.17, 8.x and 9.x). (#201)
- `Elasticsearch::Helpers.each_hit` iterates over every hit of a search with a point in time and `search_after` (Elasticsearch 7.12+), as a block or a lazy `Iterator(JSON::Any)`, and `Elasticsearch::Helpers.scan` does the same with a scroll, raising `Elasticsearch::Helpers::ScanError` if a shard fails. (#50)
- `:compression` setting (default `false`): gzip request bodies, including bulk NDJSON, and send them with `Content-Encoding: gzip`. Gzip responses are already requested and decompressed by Crystal's `HTTP::Client`, with or without it. (#45)
- `snapshot.clone`, `snapshot.cleanup_repository`, `snapshot.repository_analyze` and `snapshot.repository_verify_integrity` (9.x only, technical preview). `snapshot.get` accepts `after`, `from_sort_value`, `offset`, `order`, `size`, `slm_policy_filter`, `sort`, `state` (9.1+), `index_names`, `index_details`, `include_repository` and `verbose`. (#57)
- `indices.*` actions accept the query params of the Elasticsearch 9.6 specification (#168): `master_timeout` (`close`, `delete`, `delete_alias`, `delete_template`, `exists_alias`, `get`, `get_alias`, `get_mapping`, `get_settings`, `open`, `put_alias`, `put_template`, `update_aliases`); `wait_for_active_shards` (`close`, `open`); `allow_no_indices`, `expand_wildcards`, `ignore_unavailable` (`delete`, `forcemerge`, `recovery`); `flat_settings` (`exists`, `exists_template`); `include_defaults` (`exists`); `wait_if_ongoing` (`flush`); `wait_for_completion` (`forcemerge`); `features` (`get`); `write_index_only` (`put_mapping`); `reopen`, `timeout` (`put_settings`); `cause` (`put_template`); `dry_run`, `lazy` (`rollover`); `forbid_closed_indices`, `include_unloaded_segments` (`stats`); `all_shards`, `routing` (`validate_query`). Version notes: `include_managed_fields` (`get_index_template`) and `include_auto_calibration` (`segments`, `stats`) are 9.6+; `vector_formats` (`segments`) is 8.15+; `mode` (`resolve_index`) is 9.2+; `routing` (`validate_query`) is 9.5+; `_slice` (`validate_query`) is 9.5+ behind the `slice_indexing` feature flag; `master_timeout` on `exists_alias` and `get_alias` is 9.x only.
- `:client_cert` and `:client_key` settings (PEM file paths, `https` only) for TLS client certificate authentication (mutual TLS). Setting only one, using them with `http`, a key that does not match the certificate, or a file that cannot be loaded raises `ArgumentError`. Errors name a `:client_cert` / `:client_key` value only when it is an existing file, and PEM text given instead of a path is left out of `inspect` output. (#192)
- `cluster`, `nodes`, `tasks`, `ingest` and `snapshot` APIs accept more query params of the 9.6 specification: `cluster.allocation_explain` (`current_node`, `index`, `primary`, `shard`, `master_timeout`), `cluster.get_settings` and `put_settings` (`master_timeout`, `timeout`), `cluster.health` (`expand_wildcards`, `wait_for_no_initializing_shards`), `cluster.state` (`allow_no_indices`, `wait_for_metadata_version`, `wait_for_timeout`), `cluster.stats` (`include_remotes`, and `node_id` as a path part), `nodes.hot_threads` (`ignore_idle_threads`, `sort`), `nodes.stats` (`include_unloaded_segments`), `ingest.get_pipeline` (`summary`), `ingest.put_pipeline` (`if_version`), `snapshot.create_repository` (`verify`), `snapshot.delete` (`wait_for_completion`), `tasks.cancel` (`nodes`, `parent_task_id`, `wait_for_completion`), `tasks.get` (`timeout`, `follow_relocations`) and `tasks.list` (`nodes`, `parent_task_id`, `timeout`). Availability depends on the server version. (#169)
- `encryption` namespace with `encryption.reset` (Elasticsearch 9.5+, experimental). **Destructive:** it destroys the project encryption key, and data encrypted under it becomes unrecoverable. Raises `ArgumentError` without sending a request unless `:accept_data_loss` is exactly `true`. (#193)
- Query params from the Elasticsearch 9.6 spec for `search` (including `track_total_hits`, `allow_partial_search_results` and `_source_includes` / `_source_excludes`), `count` (`ignore_throttled`, `stats`, `terminate_after`), `explain` (`_source_includes` / `_source_excludes`), `delete_by_query` (`max_docs`), `update_by_query` (`max_docs`, `slices`, `wait_for_active_shards`), `termvectors` and `mtermvectors` (`version`, `version_type`) and `search_shards` (`master_timeout`, `_slice`). (#179)
- Typed responses for `update_as`, `delete_as`, `mget_as`, `delete_by_query_as` and `update_by_query_as`. `Types::GetResponse` gains `error` for failed `mget` items, and `found` now defaults to `false`. (#190)
- Root document APIs accept the query params of the Elasticsearch 9.6 specification: `if_seq_no`, `if_primary_term`, `require_alias`, `require_data_stream`, `include_source_on_error`, `wait_for_active_shards`, `_source_includes`, `_source_excludes`, `force_synthetic_source`, `_source_exclude_vectors` and `list_executed_pipelines`, on the endpoints that support them among `index`, `create`, `update`, `delete`, `get`, `get_source`, `exists`, `mget` and `bulk`; `get_source` also accepts `version` and `version_type`. Availability depends on the server version. (#178)
- `ml` namespace with the trained model APIs `put_trained_model`, `get_trained_models`, `get_trained_models_stats`, `delete_trained_model`, `put_trained_model_alias` and `delete_trained_model_alias` (Elasticsearch 8.x and 9.x). (#211)
- Block form of `perform_request` that yields the response before its body is read, for streaming large or incremental responses. Errors, `:ignore`, headers, authentication, `:request_timeout` and the product check work as without a block. (#197)
- `Elasticsearch::Helpers::ESQL.to_records` turns a JSON ES|QL response (row or `columnar: true` layout, with or without `drop_null_columns`) into its column list and one Hash per row, and `esql.query_records` runs a query and returns the same (Elasticsearch 8.19 / 9.x). (#199)
- `:error_trace` is accepted as a common query parameter, alongside `:filter_path`, `:human` and `:pretty`. (#219)
- `:ca_fingerprint` setting (TLS, `https` only): pins the SHA-256 fingerprint (hex, colons optional, case-insensitive) of the server certificate or of a CA in its chain, as printed by a default Elasticsearch 8/9 setup. With a CA pin the server certificate must be issued by it, unexpired and match the host; a pinned server certificate is not checked for expiry or host. A failed handshake raises `Elasticsearch::ConnectionError`. Invalid values, and combining it with `:ca_file` or `:verify => false`, raise `ArgumentError`. (#126)
- `cluster.put_component_template`, `get_component_template`, `delete_component_template` and `exists_component_template` (Elasticsearch 7.8+). (#220)
- `esql.async_query`, `esql.async_query_get`, `esql.async_query_delete` (Elasticsearch 8.13+) and `esql.async_query_stop` (8.18+). (#89)
- `with_options` returns a child client that applies `headers`, `request_timeout`, `opaque_id` and `api_key` to every request, including through its namespaces; the parent is not modified. `api_key` replaces client-level credentials; over plain `http`, `api_key` and an `Authorization` header are refused unless the client has `:allow_insecure_auth => true`. `api_key` also replaces an `Authorization` header inherited through `:headers` (and cannot be combined with one in the same call); header names merge case-insensitively.
- Added bulk helper (`Elasticsearch::Helpers::BulkIndexer`) with chunking by count and bytes, per-item error reporting and 429 retry with exponential backoff.
- `get_reindex`, `list_reindex` and `cancel_reindex` on the top-level client for the reindex task management APIs (Elasticsearch 9.5+). `task_id` is required (blank, `.` and `..` are rejected) and percent-encoded; `wait_for_completion` and the other query params are sent.
- `license` namespace: `get`, `post`, `delete`, `get_basic_status`, `get_trial_status`, `post_start_basic`, `post_start_trial`.
- `xpack` namespace: `info`, `usage`.
- `eql` namespace with `eql.search`, `eql.get`, `eql.get_status` and `eql.delete` (Elasticsearch 8.19.x and 9.x). (#55)
- Persistent, fiber-safe `HTTP::Client` connection pool (`Elasticsearch::Transport::Pool`), size set with the `:pool_size` setting (default 10). A closed pool raises `Elasticsearch::Transport::Pool::PoolClosedError`.
- `:connect_timeout` and `:request_timeout` settings, plus a per-request `:request_timeout` option that is not sent to Elasticsearch. Timeouts raise `Elasticsearch::ConnectionTimeout`.
- `Client#close` closes pooled connections.
- `reindex`, `reindex_rethrottle`, `update_by_query_rethrottle` and `delete_by_query_rethrottle` APIs (#21).
- Data stream lifecycle APIs: `indices.put_data_lifecycle`, `indices.get_data_lifecycle`,
  `indices.delete_data_lifecycle`, `indices.explain_data_lifecycle` and
  `indices.get_data_lifecycle_stats`.
- `cluster.remote_info`, `cluster.info`, `cluster.post_voting_config_exclusions`,
  `cluster.delete_voting_config_exclusions`, `nodes.reload_secure_settings` and `nodes.usage` (#56).
- Unit specs in `test/unit/client_concurrency_test.cr` for shared-client behaviour, plus `make unit-test-mt`, which runs the unit specs with `-Dpreview_mt -Dexecution_context`.
- Test harness: `ES_CRYSTAL_TEST_URL` configuration, `Elasticsearch::Test.client` shared helper, `wait_for_cluster` before the suite, `wipe_cluster` after each spec and `es_version` / `skip_unless_es` version gates (#65). The wipe refuses non-local clusters unless `ES_TEST_ALLOW_REMOTE=1`, keeps built-in stack templates, and fails loudly on unexpected responses
- `sql` namespace: `client.sql.query`, `clear_cursor`, `translate`, `get_async`, `get_async_status` and `delete_async`. Non-JSON formats (csv, txt, ...) return the raw response body String.
- `field_caps` action (`GET /{index}/_field_caps`).
- `terms_enum` action (`GET /{index}/_terms_enum`, Elasticsearch 7.14+).
- `health_report` action (`GET /_health_report/{feature}`, Elasticsearch 8.7+).
- Composable index template APIs: `indices.put_index_template`, `get_index_template`, `delete_index_template`, `exists_index_template`, `simulate_index_template`, `simulate_template` (#25).
- Data stream APIs: `indices.create_data_stream`, `get_data_stream`, `delete_data_stream`,
  `data_streams_stats`, `migrate_to_data_stream`, `promote_data_stream` and `modify_data_stream`.
- `open_point_in_time` and `close_point_in_time` APIs (#20). `search` can now be called without an index when the body contains `pit`.
- `ilm` namespace for index lifecycle management (Elasticsearch 7.x, 8.x, 9.x): `put_lifecycle`, `get_lifecycle`, `delete_lifecycle`, `explain_lifecycle`, `remove_policy`, `retry`, `move_to_step`, `get_status`, `start`, `stop` and `migrate_to_data_tiers`.
- `search_with_meta`, `get_with_meta`, `index_with_meta`, `count_with_meta` and `bulk_with_meta` return a `Response` with `status`, `headers`, `body` and `warnings`; the plain actions keep their return types. `Elasticsearch::API::Common::Response` now holds JSON and non-JSON bodies, and `JsonResponse` is kept as an alias of it. Deprecation warnings are logged via `Elasticsearch::Log`.
- `Elasticsearch::Error` and `Elasticsearch::ApiError` (with `status`, `body`, `error_type`, `reason`).
- `client.indices.split`, `client.indices.clone`, `client.indices.add_block` and `client.indices.resolve_index` (#43). `add_block` takes concrete index names (a comma-separated list is fine): wildcards and `_all` are rejected on purpose.
- Opt-in typed responses (first slice): `Elasticsearch::Types::SearchResponse(T)`, `GetResponse(T)`, `IndexResponse`, `CountResponse` and `BulkResponse` (`JSON::Serializable`, unknown fields tolerated), with `search_as`, `get_as`, `index_as`, `count_as` and `bulk_as` client methods. Existing return types are unchanged.
- `scroll` action: `POST /_search/scroll` with `scroll_id` and `scroll` sent in the request body; supports the `rest_total_hits_as_int` query parameter.
- Unit specs (`test/unit/scroll_test.cr`) that verify the request sent, using a local `HTTP::Server`.
- Added async_search APIs (`submit`, `get`, `status`, `delete`) via `client.async_search`
- HTTPS/TLS support and HTTP basic authentication (#15), needed for default Elasticsearch 8.x/9.x clusters.
  New client settings: `:scheme`, `:user`, `:password`, `:ca_file`, `:verify` and `:url`
  (e.g. `https://user:pass@host:9200`). `:host` now defaults to `localhost` and `:port` to `9200`.
- `:allow_insecure_auth` setting: sending credentials (`:user`/`:password`, URL credentials, or an API key/bearer token) over an explicit `http` scheme raises `ArgumentError` unless it is `true`, `"true"`, `"1"` or `"yes"`. Any other value keeps it off.
- `cat.*` query and path params synced with the Elasticsearch 9.6 spec. Added: `time` (all cat endpoints that take it), `bytes` (aliases, count, health, master, nodeattrs, nodes, pending_tasks, plugins, repositories, snapshots, tasks, templates, thread_pool), `expand_wildcards` (aliases, indices, segments), `include_unloaded_segments` (indices, nodes), `include_bootstrap` (plugins), `active_only` and `detailed` (recovery), `allow_closed`, `allow_no_indices`, `ignore_throttled`, `ignore_unavailable`, `local` and `master_timeout` (segments), `ignore_unavailable` (snapshots), `local` (repositories), and `nodes`, `parent_task_id`, `timeout` and `wait_for_completion` (tasks). `cat.segments` now takes `index` as a path part; `cat.thread_pool` builds `thread_pool_patterns` into the path.
- README section "Connecting to a secured cluster".
- Unit specs for URL/header construction and an optional integration spec for secured clusters
  (`test/integration/secured`, runs when `ELASTIC_PASSWORD` is set).
- `msearch`, `msearch_template`, `search_template`, `render_search_template`, `put_script`, `get_script` and `delete_script`. NDJSON bodies are sent with `Content-Type: application/x-ndjson`; String items containing a newline are rejected, and script ids are percent-encoded in the path.
- `migration` namespace: `deprecations`, `get_feature_upgrade_status`, `post_feature_upgrade` (ES 8.x, 9.x).
- `features` namespace: `get_features`, `reset_features` (experimental, test-only) (ES 8.x, 9.x).
- Inference APIs under `client.inference`: `put`, `get`, `delete`, `update`, `inference`, `text_embedding`, `sparse_embedding`, `rerank` and `completion` (#47).
- `esql.query` (`POST /_query`, ES 8.11+) with `format`, `delimiter`, `drop_null_columns` and `allow_partial_results` URL params, plus an `esql.to_hashes` helper.
- `client.security` namespace with `create_api_key`, `get_api_key`, `invalidate_api_key`, `query_api_keys`, `update_api_key` and `authenticate`. `create_api_key` supports `refresh`; `update_api_key` takes no query parameters.
- `indices.migrate_reindex`, `indices.get_migrate_reindex_status`, `indices.cancel_migrate_reindex` and `indices.create_from` for upgrading 7.x indices and data streams to 9.x (Elasticsearch 8.18+ / 9.x). `migrate_reindex` takes the spec body directly, e.g. `{"source" => {"index" => "my-data-stream"}, "mode" => "upgrade"}`.
- `make unit-test` target, run by CI on every pull request and push to master (Crystal latest, 1.0.0 and non-blocking nightly); it picks up every `*_test.cr` and `*_spec.cr` under `test/unit/`.
- Unit-test layer that needs no Elasticsearch cluster: `test/unit/support/fake_transport.cr` provides `Elasticsearch::Test::FakeClient`, which records the method, path, params and body of each request and returns a canned response. Run it with `make unit-test`.
- Transport: client `:headers` setting, per-request `headers` argument to `perform_request`, and per-request `:opaque_id` (sent as `X-Opaque-Id`, never in the query string) with optional `:opaque_id_prefix` setting.
- Default `User-Agent` and `x-elastic-client-meta` headers (disable the latter with `:enable_meta_header => false`).
- Header names and values containing CR or LF are rejected with `ArgumentError`.
- Vector search: README section, integration specs for `knn` and `retriever.knn` searches, and unit specs for the request shape. The `:type` argument of `search` is documented as ignored.
- `:compatibility_version` client setting sends `Accept`/`Content-Type` `application/vnd.elasticsearch+json; compatible-with=N` (`bulk` sends `Content-Type` `+x-ndjson`) for Elasticsearch 8.x/9.x (#18).
- `X-Elastic-Product` verification with new `Elasticsearch::UnsupportedProductError`; controlled by the `:verify_product` setting (#18).
- `:api_key`, `:api_key_id` + `:api_key`, `:bearer_token` and `:cloud_id` authentication settings. Conflicting options raise `ArgumentError`; Cloud IDs always use https, and a port is accepted on either Cloud ID segment. (#16)

### Fixed
- `search` and `search_with_meta` no longer remove `:body`, `:index` and `:type` from the arguments Hash passed to them. (#117)
- `indices.put_template` now sends its query params (`create`, `order`, `cause`, `master_timeout`); before, none reached Elasticsearch. Unknown params now raise `ArgumentError` (**breaking**). (#168)
- `cluster.allocation_explain` no longer raises `KeyError` when called without `:body`. (#169)
- `cluster.state` with `:index` but no `:metric` now requests `_cluster/state/_all/{index}` instead of sending the index in the metric position; `:metric` and `:index` also accept Arrays. (#169)
- `nodes.stats` no longer also sends `:metric`, `:index_metric` and `:node_id` as query params, and uses the `indices` metric when only `:index_metric` is given. (#169)
- `snapshot.status` can be called without `:snapshot`, or without both `:repository` and `:snapshot`, instead of raising `TypeCastError`. (#169)
- `perform_request` no longer sends the default empty `{}` body on `GET`; Elasticsearch rejects a body on some endpoints, such as `GET /`. (#228)
- Parallel first requests on one client could hang: the connection pool was created lazily without a lock, so each fiber could build its own. All requests now share one pool, and checking a connection in or out while the pool is being closed no longer raises `Channel::ClosedError`.
- `BulkIndexer` no longer calls `Time.monotonic`, which is deprecated since Crystal 1.19; it uses `Time.instant` on Crystal 1.19+ and `Time.monotonic` on older versions. CI now fails on compiler warnings in the unit specs on Crystal `latest` (`make unit-test-strict`). (#207)
- Added the `make api-coverage` target that `API_COVERAGE.md` and the README refer to, regenerated the report from the 9.6 spec to remove duplicated summary rows, and added specs that fail when a namespace appears twice in the summary table.
- A single client can now be shared across fibers running in parallel (e.g. `Fiber::ExecutionContext::Parallel`, Crystal 1.22+) without racing on lazy namespace client initialisation: `Elasticsearch::API::Client` now builds all of its namespace clients eagerly in `initialize`, and `Client#close` closes all of them (#123).
- Path segments are now percent-encoded (`URI.encode_www_form`, spaces as `%20`; `/`, `?`, `#`, `%` and others) by `Utils.__escape` instead of being HTML-escaped.
- Async search ids are percent-encoded as a single path segment (`get`, `status`, `delete`).
- `async_search.submit` no longer accepts `:min_compatible_shard_node` (not in the spec).
- `bulk` now sends its body as NDJSON (one JSON document per line, terminated by a newline) with `Content-Type: application/x-ndjson`, instead of a JSON array that Elasticsearch rejected. It accepts an array of action/source items, the combined format with a `data` key, or a pre-serialised string (sent unchanged). ([#31](https://github.com/paktek123/elasticsearch-crystal/issues/31))
- A response without a `Content-Type` header no longer raises `KeyError`; `application/vnd.elasticsearch+json` responses are parsed as JSON (#18), and an empty body no longer reaches the JSON parser.
- Boolean query parameters are sent as `true`/`false` (previously both were sent as an empty value).
- No trailing `?` is appended to the URL when there are no query parameters.
- Docs workflow uses the same pinned `install-crystal` and `checkout` (without persisted credentials) as CI, and pins `upload-pages-artifact` v5.0.0 and `deploy-pages` v5.0.1 by commit SHA.
- `cat.templates` puts `:name` in the URL path.
- `indices.get_mapping` no longer sends an empty `type` URL parameter.
- Requests, including POST, PUT, DELETE and HEAD, send `Content-Type: application/json` by default; Elasticsearch 8+ rejected POST and PUT bodies without it.
- `search` no longer puts `:q` into the URL path, and works without `:q`.
- The `ignore` option now works on every action that forwards its arguments as params, and is no longer sent to Elasticsearch as a query parameter.

### Changed
- Overrides of `perform_request` must accept `endpoint:` (or `**options`); otherwise `index`, `create` and the inference actions do not call them. (#67)
- CI: added Dependabot to keep GitHub Actions pins up to date, checked weekly, with all updates grouped into one pull request. (#188)
- API coverage report: private, feature-flagged and serverless-only endpoints are no longer counted as missing and are listed in a separate section; missing experimental and deprecated endpoints are marked, and the summary table has a "Missing (stable)" column. (#174)
- The API coverage report no longer lists common query parameters as missing from the client, or client-only options as query parameters. (#219)
- CI runs the TLS, auth and `security` specs against security-enabled Elasticsearch 8.19 and 9.6 (`integration-secured` job). `make run-secure-test` now also runs `test/integration/security/` (no longer part of `make run-test`), configured through `ELASTIC_PASSWORD`, `ES_SECURE_HOST`, `ES_SECURE_PORT` and `ES_CA_FILE`; the `ES_SECURITY_TEST` switch is removed. (#228)
- CI: added a non-blocking `crystal: nightly` build job, and the compile step now uses `--error-on-warnings` on Crystal `latest` and nightly (the `1.0.0` job keeps a plain compile).
- CI: every CI and docs job now has a timeout, and runs on `master` are no longer cancelled by newer pushes (superseded pull request runs still are).
- Settings are deep-copied on construction (nested hashes such as `:headers` included), so changing the caller's hash afterwards does not affect a shared client.
- Requests no longer open a new TCP connection each time; a broken reused connection is discarded and idempotent requests (GET, HEAD, PUT, DELETE) are retried once on a new connection. POST is never replayed by the pool.
- **Behaviour change:** when credentials are set and no `:scheme` is given, the client defaults to `https`. Previously `:user` without a scheme raised. For a local plain-http cluster, pass `:scheme => "http"` and `:allow_insecure_auth => true`.
- **Behaviour change:** 4xx/5xx responses now raise typed errors (`Elasticsearch::BadRequestError`, `AuthenticationError`, `AuthorizationError`, `NotFoundError`, `ConflictError`, or `ApiError` for other statuses) instead of being returned as a normal result. Code that inspected the returned hash for errors must now rescue these, or pass `ignore: 404` (or an array of statuses).
- **Behaviour change:** socket and IO failures now raise `Elasticsearch::ConnectionError` / `Elasticsearch::ConnectionTimeout` instead of `Socket::ConnectError` / `IO::TimeoutError`. `ping` returns `false` for these and for any API error (401/403/5xx).
- **Behaviour change:** `POST` and `PUT` requests now send query parameters (e.g. `create`, `cause`, `master_timeout`), which were previously dropped silently; so do `HEAD` requests. The path-only arguments (`index`, `type`, `id`, `node_id`, `name`, `field`) are never sent as query parameters on `POST` or `PUT`. `:body` and the client-only `:ignore`, `:request_timeout` and `:opaque_id` are never sent as query parameters for any method.
- `Client#settings` now returns a read-only copy with credentials redacted instead of the raw settings hash; settings are read once at construction, so changing them afterwards has no effect.
- Transport: `DELETE` requests now forward a non-empty request body.
- `clear_scroll` accepts a body (`{"scroll_id" => [...]}`) or `:scroll_id` (a String, comma-separated String, Array(String) or `"_all"`). It always sends the scroll IDs in the request body (`DELETE /_search/scroll`) and no longer puts them in the URL path.
- Client `inspect`/`to_s` no longer print the settings, so credentials are not leaked.
- `Client.new` now raises `ArgumentError` for an invalid `:scheme` or `:port` (see `:allow_insecure_auth` for credentials over `http`); a warning is logged when `:verify` is false on `https`.
- `Elasticsearch::API::Common::Settings` now also allows `Bool` and `Hash(String, String)` values.
- API coverage report (`scripts/api_coverage_lib.cr`) now includes query params inherited through `inherits` and those of `attachedBehaviors` (such as `CommonQueryParameters`), removing false "Query in client, not in spec" entries (e.g. `help` and `v` on cat endpoints); `API_COVERAGE.md` regenerated.
- CI runs on GitHub Actions: it builds on Crystal `latest` and the minimum supported version 1.0.0 (format check on `latest`), and runs the integration suite against Elasticsearch 8.19.27, 9.4.10, 9.5.9 and 9.6.0. `scripts/api_coverage.cr` defaults to the 9.6 specification branch. README gains a Compatibility section.

### Deprecated

- Legacy `indices.put_template` family (`/_template`) is deprecated by Elasticsearch in favour of composable templates.

### Removed
- **Breaking:** params absent from the 9.6 specification were removed (#169): `cluster.health` `wait_for_relocating_shards` (use `wait_for_no_relocating_shards`); `cluster.state` `index_templates`; `cluster.stats` `flat_settings`; `nodes.info` `_all`, `http`, `jvm`, `network`, `os`, `plugins`, `process`, `settings`, `thread_pool` and `transport` (use `metric`); `tasks.cancel` `node_id`, `parent_node` and `parent_task`; `tasks.list` `node_id`, `parent_node`, `parent_task` and `task_id` (use `nodes`, `parent_task_id` and `tasks.get`). Passing any of them raises `ArgumentError`.
- **Breaking:** query params that are not in the 9.6 specification now raise `ArgumentError` (#178):
  - `index` and `create`: `consistency`, `parent`, `percolate`, `replication`, `timestamp`, `ttl`. `create` also rejects `if_seq_no` and `if_primary_term`.
  - `update`: `consistency`, `fields`, `parent`, `percolate`, `replication`, `script` (send it in `:body`), `timestamp`, `ttl`, `version`, `version_type` (use `if_seq_no` and `if_primary_term`).
  - `delete`: `consistency`, `parent`, `replication`.
  - `get`: `fields` (use `stored_fields`), `parent`, `_source_include`, `_source_exclude`, `_source_transform`.
  - `get_source`: `fields`, `parent`, `_source_include`, `_source_exclude`.
  - `exists`: `parent`, `_source_include`, `_source_exclude`.
  - `mget` and `bulk`: `fields`, `_source_include`, `_source_exclude`; `mget` also `parent`.
  - Use `_source_includes` and `_source_excludes` in place of the singular names.

**BREAKING:** removes public methods (list below). The next release must be a minor version bump.


APIs that no longer exist in Elasticsearch 8/9 have been removed:

- `benchmark`, `abort_benchmark`, `list_benchmarks` (never GA). No replacement.
- `count_percolate` (removed in 6.0). No replacement.
- `indices.delete_mapping` (removed in 2.0). No replacement.
- `indices.put_warmer`, `indices.get_warmer`, `indices.delete_warmer` (removed in 5.0). No replacement.
- `indices.optimize` (removed in 5.0). Use `indices.forcemerge`.
- `indices.status` (removed in 2.0). Use `indices.stats` or `indices.recovery`.
- `indices.seal` (removed in 6.0). No replacement.
- `indices.snapshot_index` (removed in 2.0). No replacement.
- `indices.flush_synced` (removed in 8.0). Use `indices.flush`.
- `indices.upgrade` (removed in 8.0). No replacement.
- `indices.exists_type` (removed in 8.0). No replacement.
- `indices.get_aliases`: the per-index `/{index}/_aliases` route is gone and is not in the 8/9 spec. Use `indices.get_alias`.
- `nodes.shutdown` (removed in 2.0; Elasticsearch now has a separate node shutdown API). No replacement.
- **Breaking:** cat params that are not in the 9.6 spec now raise `ArgumentError`: `local` on `cat.count`, `cat.fielddata`, `cat.health`, `cat.indices`, `cat.nodes`, `cat.recovery` and `cat.shards`; `master_timeout` on `cat.count`, `cat.fielddata`, `cat.health` and `cat.recovery`; `node_id`, `parent_node` and `parent_task` on `cat.tasks` (use `nodes` and `parent_task_id`); `full_id` and `size` on `cat.thread_pool`. `local` stays accepted on `cat.aliases` because Elasticsearch 8.19 still supports it (8.x only, removed in 9.0).
- **Breaking:** query params that are not in the Elasticsearch 9.6 spec are no longer accepted and now raise `ArgumentError` (#179):
  - `search`: `fielddata_fields`, `fields`, `ignore_indices`, `lowercase_expanded_terms`, `query_cache`, `source`, `_source_include`, `_source_exclude` (use `_source_includes` / `_source_excludes`); `fields` and `fielddata_fields` were previously always sent, possibly empty
  - `count`: `lowercase_expanded_terms`
  - `explain`: `fields`, `lowercase_expanded_terms`, `parent`, `source`, `_source_include`, `_source_exclude` (use `_source_includes` / `_source_excludes`)
  - `delete_by_query`: `size` (use `max_docs`), `_source`, `_source_include`, `_source_exclude`
  - `update_by_query`: `size` (use `max_docs`), `consistency`, `explain`, `fields`, `fielddata_fields`, `lowercase_expanded_terms`, `suggest_field`, `suggest_mode`, `suggest_size`, `suggest_text`, `track_scores`, `_source`, `_source_include`, `_source_exclude`
  - `termvectors` and `mtermvectors`: `parent`
- **Breaking:** `indices.*` actions no longer accept query params that are not in the Elasticsearch specification; passing one now raises `ArgumentError`. (#168)
  - `ignore_indices`: `close`, `exists`, `exists_alias`, `flush`, `get_alias`, `get_field_mapping`, `get_mapping`, `get_settings`, `open`, `put_mapping`, `put_settings`, `refresh`, `segments`, `stats`
  - `update_all_types`: `create`, `put_mapping`
  - `operation_threading`: `shard_stores`, `validate_query`
  - `field_data`, `recycler`, `request_cache`: `clear_cache`
  - `full`, `refresh`: `flush`
  - `prefix`: `get_settings` (also no longer used as a path segment)
  - `ignore_conflicts`: `put_mapping`
  - `include_defaults`: `put_settings`
  - `timeout`, `flat_settings`: `put_template`
  - `wait_for_no_relocating_shards`: `shrink`
  - `types`: `stats`
  - `lowercase_expanded_terms`: `validate_query`
