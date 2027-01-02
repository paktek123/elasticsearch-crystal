![CI](https://github.com/paktek123/elasticsearch-crystal/actions/workflows/ci.yml/badge.svg?branch=master)

<a href="https://github.com/sponsors/paktek123" target="_blank"><img src="https://img.shields.io/badge/Sponsor-%E2%9D%A4-ea4aaa?logo=githubsponsors&logoColor=white" alt="Sponsor on GitHub"></a>

# Elasticsearch-crystal

Elasticsearch Library for Crystal Lang. Heavily inspired by Ruby Elasticsearch Library.

API reference: https://paktek123.github.io/elasticsearch-crystal/

## Installation

```
dependencies:
  elasticsearch-crystal:
    github: paktek123/elasticsearch-crystal
    version: ~> 0.17.0
```

## Compatibility

- Elasticsearch: 8.19 and 9.4 to 9.6 are tested in CI (8.19.27, 9.4.10, 9.5.9 and 9.6.0). Elasticsearch 7.x reached end of support on 2026-01-15 and is untested. See the [Elastic end of life dates](https://www.elastic.co/support/eol).
- Crystal: `>= 1.0.0, < 2.0.0`. CI tests 1.0.0 and the latest release (currently 1.22.3).

## Usage

```
require "elasticsearch-crystal/elasticsearch/api"

client = Elasticsearch::API::Client.new({:host => "localhost", :port => 9250})

# create an index
client.indices.create({:index => "test_index", :body => {"mappings" => {"properties" => {"title" => {"type" => "text"}}}}})
client.cat.indices

# documents: without :id the server generates one.
# Elasticsearch 8 and 9 have no mapping types: a :type argument is ignored, and a
# warning is logged to the "elasticsearch" Log source.
# The document APIs raise ArgumentError for a nil, blank, "." or ".." :index or :id
# (index and create treat a nil :id as no id).
client.index({:index => "test_index", :body => {"title" => "foo"}})
client.index({:index => "test_index", :id => "1", :body => {"title" => "foo"}})
client.get({:index => "test_index", :id => "1"})
client.exists({:index => "test_index", :id => "1"})
client.delete({:index => "test_index", :id => "1"})

# reindex from one index to another (wait_for_completion=false returns a task id)
client.reindex({:wait_for_completion => "false", :body => {"source" => {"index" => "src"}, "dest" => {"index" => "dst"}}})
client.reindex_rethrottle({:task_id => "node:123", :requests_per_second => "-1"})

# For getting back JSON 

client.cat.indices({:format => "json"}).as(JSON::Any)

# component templates, transforms and ML tables (ml_jobs, ml_datafeeds,
# ml_data_frame_analytics, ml_trained_models)
client.cat.component_templates({:name => "logs*", :v => true})
client.cat.transforms({:format => "json"})
client.cat.ml_trained_models({:h => "id,heap_size,operations"})

# true/false: does the document have a `_source`?
client.exists_source({:index => "test_index", :id => "1"})
# circuit breaker statistics (9.3+)
client.cat.circuit_breaker({:circuit_breaker_patterns => "parent", :v => true})
# repositories metering (7.16+, experimental)
client.nodes.get_repositories_metering_info({:node_id => "_all"})
client.nodes.clear_repositories_metering_archive({:node_id => "_all", :max_archive_version => 5})

# resize and block APIs (split/clone need the source index to be write-blocked)
client.indices.add_block({:index => "test_index", :block => "write"})
client.indices.split({:index => "test_index", :target => "test_split", :body => {"settings" => {"index.number_of_shards" => 2}}})
client.indices.clone({:index => "test_index", :target => "test_clone"})
client.indices.resolve_index({:name => "test_*"})
client.indices.remove_block({:index => "test_index", :block => "write"}) # 9.1+
# index maintenance (disk_usage and field_usage_stats are experimental)
client.indices.disk_usage({:index => "test_index", :run_expensive_tasks => true})
client.indices.field_usage_stats({:index => "test_index"})
client.indices.reload_search_analyzers({:index => "test_index"})
# downsample needs a write-blocked time series (TSDS) index
client.indices.downsample({:index => "tsds-index", :target_index => "tsds-index-1h", :body => {"fixed_interval" => "1h"}})
# data streams (requires a matching index template with `data_stream: {}`)
client.indices.create_data_stream({:name => "logs-app"})
client.indices.get_data_stream({:name => "logs-*"})
client.indices.data_streams_stats({:name => "logs-app"})
# failure store and other data stream options (8.19+)
client.indices.put_data_stream_options({:name => "logs-app", :body => {"failure_store" => {"enabled" => true}}})
client.indices.get_data_stream_options({:name => "logs-app"})
client.indices.delete_data_stream_options({:name => "logs-app"})
# data stream settings (9.1+) and mappings (get 9.1+, put 9.2+)
client.indices.put_data_stream_settings({:name => "logs-app", :body => {"index.number_of_shards" => 2}})
client.indices.get_data_stream_settings({:name => "logs-app"})
client.indices.put_data_stream_mappings({:name => "logs-app", :body => {"properties" => {"user" => {"type" => "keyword"}}}})
client.indices.get_data_stream_mappings({:name => "logs-app"})
client.indices.delete_data_stream({:name => "logs-app"})

# Bulk requests are sent as NDJSON (one JSON document per line).
# Pass action and source lines as an array...
client.bulk({:index => "test_index", :body => [
  {"index" => {"_id" => "1"}},
  {"title" => "foo"},
  {"delete" => {"_id" => "2"}},
]})

# ...or put the source in a `data` key of the action...
client.bulk({:index => "test_index", :body => [
  {"index" => {"_id" => "1", "data" => {"title" => "foo"}}},
  {"delete" => {"_id" => "2"}},
]})

# ...or pass a pre-built NDJSON string, which is sent unchanged.
client.bulk({:index => "test_index", :body => %({"index":{"_id":"1"}}\n{"title":"foo"}\n)})
```

Feature detection (e.g. before calling ML or security APIs):

```
info = client.xpack.info({:categories => "features"}).as(JSON::Any)
if info["features"]["ml"]["available"].as_bool
  # safe to call ML APIs
end

client.license.get.as(JSON::Any)["license"]["type"]
```

### Point in time (PIT) pagination

Open a PIT, page through results with `search_after`, then close it. When the body
contains `pit`, `search` is called without an index.

```
pit = client.open_point_in_time({:index => "my_index", :keep_alive => "1m"}).as(JSON::Any)
pit_id = pit["id"].as_s

body = {
  "size"  => 100,
  "query" => {"match_all" => {} of String => String},
  "pit"   => {"id" => pit_id, "keep_alive" => "1m"},
  "sort"  => [{"created_at" => "asc"}, {"_shard_doc" => "asc"}],
}
page = client.search({:body => body}).as(JSON::Any)

# next page: pass the sort values of the last hit as `search_after`
last_sort = page["hits"]["hits"].as_a.last["sort"]
body["search_after"] = last_sort
page = client.search({:body => body}).as(JSON::Any)

client.close_point_in_time({:body => {"id" => pit_id}})
```

### Index templates

Composable index templates (Elasticsearch 7.8+) are the replacement for the legacy `indices.put_template` family (`/_template`), which is deprecated.

```
client.cluster.put_component_template({:name => "logs-settings", :body => {"template" => {"settings" => {"number_of_shards" => 1}}}})
client.indices.put_index_template({:name => "logs", :body => {"index_patterns" => ["logs-*"], "composed_of" => ["logs-settings"]}})
client.indices.get_index_template({:name => "logs"})
client.indices.exists_index_template({:name => "logs"})
client.indices.simulate_index_template({:name => "logs-2024"})
client.indices.delete_index_template({:name => "logs"})

client.cluster.get_component_template({:name => "logs-settings"})
client.cluster.exists_component_template({:name => "logs-settings"})
client.cluster.delete_component_template({:name => "logs-settings"}) # after the index templates using it
```

Supported namespaces: `cat`, `cluster`, `indices`, `ingest`, `nodes`, `snapshot`, `tasks` and `ilm` (index lifecycle management: `put_lifecycle`, `get_lifecycle`, `delete_lifecycle`, `explain_lifecycle`, `remove_policy`, `retry`, `move_to_step`, `get_status`, `start`, `stop`, `migrate_to_data_tiers`).

The `rollup` namespace (`put_job`, `get_jobs`, `delete_job`, `start_job`, `stop_job`, `get_rollup_caps`, `get_rollup_index_caps`, `rollup_search`) is **deprecated** since Elasticsearch 8.11 in favor of downsampling (`indices.downsample`). Use it to manage rollup jobs you already have; 8.15+ refuses to create jobs on clusters without existing rollup usage.

```
client.ilm.put_lifecycle({:policy => "my_policy", :body => {"policy" => {"phases" => {"hot" => {"actions" => {} of String => String}}}}})
client.ilm.explain_lifecycle({:index => "my_index"})
```

### Response metadata

By default actions return only the response body. The `search`, `get`, `index`, `count`
and `bulk` actions also have a `_with_meta` variant (`search_with_meta`, ...) that returns
the full `Response`, which exposes `status`, `headers`, `body` and `warnings` (parsed from
the `Warning` header). `[]` and `[]?` delegate to the JSON body.

```
response = client.search_with_meta({:index => "test_index"})

response.status    # => 200
response.headers   # => HTTP::Headers
response.warnings  # => ["[types removal] ... is deprecated"]
response["hits"]["total"]
```

Server deprecation warnings are also logged at `warn` level via `Elasticsearch::Log`
(source `elasticsearch`). Other actions only return the body for now.
### Scrolling

```
# start a scrolling search, then keep fetching pages until no hits are returned
response = client.search({:index => "test_index", :scroll => "1m", :size => "100"}).as(JSON::Any)
scroll_id = response["_scroll_id"].as_s
hits = response["hits"]["hits"].as_a

until hits.empty?
  # ... process hits ...
  # scroll_id and scroll are sent in the request body (POST /_search/scroll)
  response = client.scroll({:scroll_id => scroll_id, :scroll => "1m"}).as(JSON::Any)
  scroll_id = response["_scroll_id"].as_s
  hits = response["hits"]["hits"].as_a
end

# release the scroll context (body form, preferred since Elasticsearch 7.0)
client.clear_scroll({:body => {"scroll_id" => [scroll_id]}})

# or clear every open scroll context (IDs are sent in the body, not the URL)
client.clear_scroll({:scroll_id => "_all"})
```

`client.scroll` also accepts `:rest_total_hits_as_int => "true"`.

### Multi search, search templates and stored scripts

```
# msearch: header/body pairs, sent as NDJSON (Content-Type: application/x-ndjson)
client.msearch({:index => "test_index", :body => [
  {} of String => String, {"query" => {"match" => {"title" => "foo"}}},
  {} of String => String, {"query" => {"match" => {"title" => "bar"}}},
]})

# stored mustache template: put, render, execute, delete
client.put_script({:id => "my_template", :body => {"script" => {
  "lang"   => "mustache",
  "source" => {"query" => {"match" => {"title" => "{{q}}"}}},
}}})
client.get_script({:id => "my_template"})
client.render_search_template({:id => "my_template", :body => {"params" => {"q" => "foo"}}})
client.search_template({:index => "test_index", :body => {"id" => "my_template", "params" => {"q" => "foo"}}})
client.delete_script({:id => "my_template"})

# inline template, and multi search with templates (NDJSON)
client.search_template({:index => "test_index", :body => {
  "source" => {"query" => {"match" => {"title" => "{{q}}"}}}, "params" => {"q" => "foo"},
}})
client.msearch_template({:index => "test_index", :body => [
  {} of String => String, {"id" => "my_template", "params" => {"q" => "foo"}},
]})
```

### Preparing for an upgrade

```
# Check the cluster (or specific indices) for deprecated settings and features
client.migration.deprecations
client.migration.deprecations({:index => "test_index"})

# Check whether system features need to be upgraded, then start the upgrade
client.migration.get_feature_upgrade_status
client.migration.post_feature_upgrade

# List features that can be included in snapshots
client.features.get_features
```

`client.features.reset_features` is experimental and deletes system data; use it only on test clusters.

### Inference and semantic search

```
# list inference endpoints, then run inference against a built-in endpoint
client.inference.get
client.inference.sparse_embedding({:inference_id => ".elser-2-elasticsearch", :body => {"input" => "hello"}})

# create an index with a semantic_text field and run a semantic query
client.indices.create({:index => "semantic_index", :body => {"mappings" => {"properties" => {
  "content" => {"type" => "semantic_text", "inference_id" => ".elser-2-elasticsearch"}}}}})
client.search({:index => "semantic_index", :body => {"query" => {"semantic" => {"field" => "content", "query" => "hello"}}}})
```

`put_<service>` methods create an endpoint for one service; `task_type` is required and the body is sent as given:

```
client.inference.put_openai({:task_type => "text_embedding", :inference_id => "my-openai", :body => {
  "service" => "openai",
  "service_settings" => {"api_key" => ENV["OPENAI_API_KEY"], "model_id" => "text-embedding-3-small"}
}})
```

The services are `ai21`, `alibabacloud`, `amazonbedrock`, `amazonsagemaker`, `anthropic`, `azureaistudio`, `azureopenai`, `cohere`, `contextualai`, `custom`, `deepseek`, `elasticsearch`, `elser`, `fireworksai`, `googleaistudio`, `googlevertexai`, `groq`, `hugging_face`, `jinaai`, `llama`, `mistral`, `nvidia`, `openai`, `openshift_ai`, `voyageai` and `watsonx`. Some exist only on newer 9.x releases.

Available methods: `put`, `put_<service>`, `get`, `delete`, `update`, `inference`, `text_embedding`, `sparse_embedding`, `rerank`, `completion`, `embedding` (Elasticsearch 9.4+, experimental), `chat_completion` (9.6+), and `decision` and `document_extraction` (9.6+, experimental).
`chat_completion` is the non-streaming API, named `non_streaming_chat_completion` in the 9.6 specification and elasticsearch-py 9.6.0.
`put`, `put_<service>` and `update` bodies can carry provider credentials (`service_settings.api_key`) and the client speaks plain HTTP, so use them over a trusted network or a TLS-terminating proxy.

```
# Elasticsearch 9.6+, against a `chat_completion` endpoint you have created
client.inference.chat_completion({:inference_id => "my-chat", :body => {"messages" => [{"role" => "user", "content" => "hello"}]}})
```

`stream_completion` (8.16+) and `chat_completion_streaming` (8.18+, also available as `chat_completion_unified`) yield each server-sent event as a `JSON::Any` while the answer is generated. An HTTP error, or an `error` event in the middle of the stream, raises `Elasticsearch::ApiError` or a subclass. For chat completion errors, `reason` is the error `message`; `error.body` has the provider-specific details (`code`, `type`, `param`). `break` stops reading.

```
client.inference.stream_completion({:inference_id => "my-completion", :body => {"input" => "What is Crystal?"}}) do |event|
  event["completion"].as_a.each { |part| print part["delta"].as_s }
end

body = {"messages" => [{"role" => "user", "content" => "What is Crystal?"}]}
client.inference.chat_completion_streaming({:inference_id => "my-chat", :body => body}) do |event|
  print event.dig?("choices", 0, "delta", "content").try(&.as_s?)
end
```

### Trained model upload

To load a PyTorch model (as [eland](https://github.com/elastic/eland) does), create its configuration with `ml.put_trained_model`, then upload the vocabulary and the definition with `ml.put_trained_model_vocabulary` and `ml.put_trained_model_definition_part`. Needs a trial or platinum license (or higher).

```
client.ml.put_trained_model_vocabulary({:model_id => "my-model", :body => {"vocabulary" => vocabulary}})
# parts are numbered from 0; `definition` is the base64 encoded part
client.ml.put_trained_model_definition_part({:model_id => "my-model", :part => 0, :body => {
  "definition" => definition, "total_definition_length" => total_length, "total_parts" => 1,
}})
```

### Trained model deployments (ELSER)

Deployments need a trial or platinum license (or higher) and a machine learning node.

```
# download ELSER, then wait until `fully_defined` is true
client.ml.put_trained_model({:model_id => ".elser_model_2", :body => {"input" => {"field_names" => ["text_field"]}}})
client.ml.get_trained_models({:model_id => ".elser_model_2", :include => "definition_status"})

client.ml.start_trained_model_deployment({:model_id => ".elser_model_2", :deployment_id => "my-elser", :wait_for => "started"})
client.ml.infer_trained_model({:model_id => "my-elser", :body => {"docs" => [{"text_field" => "hello world"}]}})

client.ml.update_trained_model_deployment({:model_id => "my-elser", :body => {"number_of_allocations" => 2}})
client.ml.clear_trained_model_deployment_cache({:model_id => "my-elser"})
client.ml.stop_trained_model_deployment({:model_id => "my-elser"})
```

### Anomaly detection jobs

Anomaly detection needs a trial or paid (platinum or higher) license and a machine learning node.

```
client.ml.put_job({:job_id => "requests", :body => {
  "analysis_config"  => {"bucket_span" => "15m", "detectors" => [{"function" => "count"}]},
  # timestamps are milliseconds since the epoch (the default format)
  "data_description" => {"time_field" => "timestamp", "time_format" => "epoch_ms"},
}})
client.ml.open_job({:job_id => "requests"})
# deprecated in favour of datafeeds; documents are sent as NDJSON
client.ml.post_data({:job_id => "requests", :body => [{"timestamp" => 1_700_000_000_000_i64}]})
client.ml.close_job({:job_id => "requests"})

# a datafeed reads the documents from an index instead
client.ml.put_datafeed({:datafeed_id => "requests-feed", :body => {"job_id" => "requests", "indices" => ["requests"]}})
client.ml.preview_datafeed({:datafeed_id => "requests-feed"})
client.ml.open_job({:job_id => "requests"})
client.ml.start_datafeed({:datafeed_id => "requests-feed", :start => "0"})
client.ml.stop_datafeed({:datafeed_id => "requests-feed"})
client.ml.close_job({:job_id => "requests"})
```

Also: `ml.reset_job`, `flush_job` (deprecated in 9.x), `forecast`, `delete_forecast` and `estimate_model_memory`. Datafeeds: `ml.get_datafeeds`, `get_datafeed_stats`, `update_datafeed` and `delete_datafeed`.

Read the results with `ml.get_buckets`, `get_records`, `get_influencers`, `get_overall_buckets` and `get_categories`:

```
client.ml.get_records({:job_id => "requests", :record_score => 75, :sort => "record_score", :desc => true})
```

Model snapshots: `ml.get_model_snapshots`, `update_model_snapshot`, `revert_model_snapshot`, `delete_model_snapshot`, `upgrade_job_snapshot` and `get_model_snapshot_upgrade_stats`.

### Data frame analytics

Data frame analytics needs a trial or paid (platinum or higher) license and a machine learning node.

```
job = {"source" => {"index" => "requests"}, "dest" => {"index" => "requests-outliers"},
       "analysis" => {"outlier_detection" => {} of String => String}}
client.ml.explain_data_frame_analytics({:body => job})
client.ml.put_data_frame_analytics({:id => "outliers", :body => job})
client.ml.start_data_frame_analytics({:id => "outliers"})
```

Also: `ml.preview_data_frame_analytics`, `stop_data_frame_analytics` and `evaluate_data_frame`.

### ML calendars, filters and maintenance

These need a trial or paid (platinum or higher) license.

- Calendars: `ml.put_calendar`, `get_calendars`, `delete_calendar`, `put_calendar_job`, `delete_calendar_job`, `post_calendar_events`, `get_calendar_events`, `delete_calendar_event`
- Filters: `ml.put_filter`, `get_filters`, `update_filter`, `delete_filter`
- Maintenance: `ml.delete_expired_data`, `set_upgrade_mode`, `get_memory_stats` (Elasticsearch 8.2+)

```
client.ml.put_filter({:filter_id => "safe_domains", :body => {"items" => ["example.com"]}})
client.ml.get_memory_stats
```

### Security API keys

```
# Create an API key (requires a security-enabled cluster and an authenticated client)
response = client.security.create_api_key({:body => {"name" => "my-app-key"}}).as(JSON::Any)

# Never print or log these values
id = response["id"].as_s
encoded = response["encoded"].as_s

client.security.get_api_key({:id => id})
client.security.authenticate
client.security.invalidate_api_key({:body => {"ids" => [id]}})

# Build a client that authenticates with the key. How the key is passed to the
# client depends on the authentication support in your version; the HTTP header
# it sends is `Authorization: ApiKey <encoded>`. Load it from the environment:
api_key = ENV["ES_API_KEY"] # placeholder, never hardcode a real key
```

Also available: `query_api_keys` and `update_api_key` (`:id`, optional `:body`). `create_api_key` accepts `:refresh`; `update_api_key` takes no query parameters. `invalidate_api_key` does not raise on failure: check `invalidated_api_keys` and `error_count` in the response.

`grant_api_key` (`:body`, optional `:refresh`) creates a key on behalf of another user from that user's credentials, and `bulk_update_api_keys` (`:body`, Elasticsearch 8.5+) applies one update to several keys:

```crystal
granted = client.security.grant_api_key({:body => {
  "grant_type" => "password",
  "username"   => "jdoe",
  "password"   => ENV["ES_USER_PASSWORD"],
  "api_key"    => {"name" => "jdoe-key"},
}}).as(JSON::Any)

client.security.bulk_update_api_keys({:body => {"ids" => [granted["id"].as_s], "metadata" => {"team" => "search"}}})
```

Connect over `https` when using these APIs, as `create_api_key` and `grant_api_key` return secrets (`api_key` and `encoded`); see [Connecting to a secured cluster](#connecting-to-a-secured-cluster).

### Service account tokens

Services such as Fleet Server authenticate with a service account token (Elasticsearch 7.13+), sent as a bearer token.

```crystal
# `client` is an administrator client connected over https
account = {:namespace => "elastic", :service => "fleet-server"}
created = client.security.create_service_token(account.merge({:name => "my-token"})).as(JSON::Any)
# The value is only returned here and never expires: store it in a secret manager, never log it
secret = created["token"]["value"].as_s

# In the service, load the token from the environment
service = Elasticsearch::API::Client.new({
  :host         => "localhost",
  :port         => 9200,
  :ca_file      => "http_ca.crt",
  :bearer_token => ENV["ES_SERVICE_TOKEN"],
})
service.security.authenticate # "username" is "elastic/fleet-server"

# Delete the token once it is no longer needed
client.security.delete_service_token(account.merge({:name => "my-token"}))
```

Also available: `get_service_accounts`, `get_service_credentials` and `clear_cached_service_tokens`; OAuth2 tokens with `get_token` and `invalidate_token`; and `create_cross_cluster_api_key` and `update_cross_cluster_api_key` (8.10+).

### User-managed service accounts

Elasticsearch 9.6+ lets you create service accounts in namespaces of your own (`elastic` is reserved). Create their tokens with `create_service_token`, as above.

```crystal
account = {:namespace => "my-app", :service => "worker"}
# Replaces an existing account: omitted fields get their defaults, so `enabled` is true
client.security.put_user_managed_service_account(account.merge({:body => {"roles" => ["logs-reader"]}}))
client.security.get_service_accounts(account.merge({:with_profile_uid => "true"}))
client.security.get_service_accounts({:type => "user_managed"}) # omitting :type lists built-in accounts only here
# Rejected while the account has tokens, unless :force => "true", which leaves them behind
client.security.delete_user_managed_service_account(account)
```

Both `put_user_managed_service_account` and `delete_user_managed_service_account` accept `:refresh` and need the `manage_security` privilege.

### Security roles, role mappings and privileges

```
client.security.put_role({:name => "logs-reader", :body => {"indices" => [{"names" => ["logs-*"], "privileges" => ["read"]}]}})
client.security.put_role_mapping({:name => "ops", :body => {"roles" => ["logs-reader"], "enabled" => true, "rules" => {"field" => {"username" => "jdoe"}}}})
client.security.get_role({:name => "logs-reader"}) # omit :name to list all; same for get_role_mapping
client.security.has_privileges({:body => {"cluster" => ["monitor"]}}) # :user checks a named user
client.security.get_user_privileges
client.security.get_builtin_privileges
client.security.delete_role_mapping({:name => "ops"})
client.security.delete_role({:name => "logs-reader"})

# Several roles at once, and paginated queries (bulk and query_role: 8.15+, query_user: 8.14+)
client.security.bulk_put_role({:body => {"roles" => {"logs-reader" => {"cluster" => ["monitor"]}}}})
client.security.query_role({:body => {"query" => {"prefix" => {"name" => "logs-"}}, "size" => 20}})
client.security.query_user({:body => {"query" => {"term" => {"roles" => "logs-reader"}}}})
client.security.bulk_delete_role({:body => {"names" => ["logs-reader"]}})
```

The `put_*`, `delete_*`, `bulk_put_role` and `bulk_delete_role` calls accept `:refresh`; `query_user` accepts `:with_profile_uid`. The bulk calls report roles that failed under `errors` in the response instead of raising. `get_role` accepts `:include_implicit` (Elasticsearch 9.5+; older versions reject it).

### Security settings and stats

```
client.security.get_settings # keys "security", "security-profile" and "security-tokens"
client.security.update_settings({:body => {"security" => {"index.auto_expand_replicas" => "0-all"}}})
client.security.get_stats # per-node statistics, Elasticsearch 9.2+
```

Elasticsearch rejects settings for a security index that does not exist yet.

### Security application privileges and caches

```
client.security.put_privileges({:body => {"myapp" => {"read" => {"actions" => ["data:read/*"]}}}})
client.security.get_privileges({:application => "myapp", :name => "read"}) # omit :name, or both, to list more
client.security.delete_privileges({:application => "myapp", :name => "read"})

# Evict cached entries, e.g. after changing realms or roles. "*" clears everything
client.security.clear_cached_privileges({:application => "myapp"})
client.security.clear_cached_realms({:realms => "*", :usernames => ["jdoe"]}) # omit :usernames for all users
client.security.clear_cached_roles({:name => "logs-reader"})
client.security.clear_api_key_cache({:ids => "*"})
```

`:name`, `:realms`, `:ids` and the `:application` of `clear_cached_privileges` also accept an Array. The `:application` of `get_privileges` and `delete_privileges` is a single name (`get_privileges` supports `*` and a trailing wildcard). `put_privileges` and `delete_privileges` accept `:refresh`.

### Security native users

```
# Requires a security-enabled cluster; passwords travel in the body, so use https
client.security.put_user({:username => "jdoe", :body => {"password" => ENV["ES_USER_PASSWORD"], "roles" => ["monitoring_user"]}})
client.security.get_user({:username => "jdoe"}) # omit :username to list every user
client.security.disable_user({:username => "jdoe"})
client.security.enable_user({:username => "jdoe"})
client.security.change_password({:username => "jdoe", :body => {"password" => ENV["ES_NEW_PASSWORD"]}})
client.security.delete_user({:username => "jdoe"})
```

`change_password` without `:username` changes the password of the authenticated user. `put_user`, `delete_user` and `change_password` accept `:refresh`. The specification also lists it for `enable_user` and `disable_user`, but Elasticsearch rejects it there with a 400 error, so leave it out. `get_user` accepts `:with_profile_uid` (Elasticsearch 8.5+).

### Security user profiles

Elasticsearch 8.2+ and 9.x. Elastic designed these APIs for Kibana and its own solutions, and may change or remove them. Before Elasticsearch 9.4, `suggest_user_profiles` and `has_privileges_user_profile` need a Standard or higher (or trial) license.

```
# :password is the password of the user being activated, so use https
profile = client.security.activate_user_profile({:body => {"grant_type" => "password", "username" => "jdoe", "password" => ENV["ES_USER_PASSWORD"]}}).as(JSON::Any)
uid = profile["uid"].as_s

client.security.get_user_profile({:uid => uid, :data => "*"}) # :uid may be an Array
client.security.update_user_profile_data({:uid => uid, :body => {"labels" => {"team" => "search"}, "data" => {"theme" => "dark"}}})
client.security.suggest_user_profiles({:body => {"name" => "jdoe"}})
client.security.has_privileges_user_profile({:body => {"uids" => [uid], "privileges" => {"cluster" => ["monitor"]}}}) # 8.3+
client.security.disable_user_profile({:uid => uid})
client.security.enable_user_profile({:uid => uid})
```

`update_user_profile_data` accepts `:if_seq_no`, `:if_primary_term` and `:refresh`; `enable_user_profile` and `disable_user_profile` accept `:refresh`.

### Security SAML and OpenID Connect

For a web app other than Kibana that runs single sign-on through Elasticsearch. These need a configured SAML or OpenID Connect realm and a license that includes it (or a trial). Request bodies are passed through as given; the returned tokens, `state` and `nonce` are secrets.

```
# SAML: redirect the user to "redirect", then exchange the response posted back to your app
prepared = client.security.saml_prepare_authentication({:body => {"realm" => "saml1"}}).as(JSON::Any)
tokens = client.security.saml_authenticate({:body => {"content" => saml_response, "ids" => [prepared["id"].as_s]}}).as(JSON::Any)
client.security.saml_logout({:body => {"token" => tokens["access_token"].as_s, "refresh_token" => tokens["refresh_token"].as_s}})
client.security.saml_invalidate({:body => {"query_string" => logout_request_query, "realm" => "saml1"}})
client.security.saml_complete_logout({:body => {"realm" => "saml1", "ids" => [logout_id], "query_string" => logout_response_query}})
client.security.saml_service_provider_metadata({:realm_name => "saml1"})

# OpenID Connect: keep "state" and "nonce" in the user's session
prepared = client.security.oidc_prepare_authentication({:body => {"realm" => "oidc1"}}).as(JSON::Any)
tokens = client.security.oidc_authenticate({:body => {"realm" => "oidc1", "redirect_uri" => callback_url, "state" => prepared["state"].as_s, "nonce" => prepared["nonce"].as_s}}).as(JSON::Any)
client.security.oidc_logout({:body => {"token" => tokens["access_token"].as_s}})
```

### Security enrollment, PKI delegation and API key cloning

```
client.security.enroll_node   # cluster with auto-configured security
client.security.enroll_kibana # meant for internal use by Kibana
client.security.delegate_pki({:body => {"x509_certificate_chain" => [certificate_base64_der]}}) # PKI realm with delegation
client.security.clone_api_key({:body => {"api_key" => ENV["ES_API_KEY"], "name" => "copy"}}) # 9.4+, experimental
```

These responses hold private keys or credentials, so connect over `https` and never log them. `clone_api_key` accepts `:refresh`.

For more example see under the `test` folder

## Vector search

Create an index with a `dense_vector` mapping, index some documents and run a kNN search:

```
client.indices.create({:index => "vectors", :body => {
  "mappings" => {"properties" => {
    "vec" => {"type" => "dense_vector", "dims" => 3, "index" => true, "similarity" => "cosine"}
  }}
}})

client.search({:index => "vectors", :body => {
  "knn" => {"field" => "vec", "query_vector" => [0.1, 0.9, 0.0], "k" => 1, "num_candidates" => 10}
}})

# ES >= 8.16 / 9.x: the same query as a retriever
client.search({:index => "vectors", :body => {
  "retriever" => {"knn" => {"field" => "vec", "query_vector" => [0.1, 0.9, 0.0], "k" => 1, "num_candidates" => 10}}
}})
```

On Elasticsearch 9.3+, a `float` vector can also be indexed as the base64 string of its big-endian `Float32` values, which is smaller than a JSON array and faster to parse. Elasticsearch 8.19 and 9.0 to 9.2 reject this form.

```crystal
packed = Elasticsearch::Helpers.pack_dense_vector([0.1, 0.9, 0.0])
client.index({:index => "vectors", :body => {"vec" => packed}})
Elasticsearch::Helpers.unpack_dense_vector(packed) # => Array(Float32)
```

On Elasticsearch 9.4+, `query_vector` can be that base64 string too, in a hand-written body or with `DSL::Q.knn`, `DSL::R.knn` and `DSL::Search#knn`:

```crystal
packed = Elasticsearch::Helpers.pack_dense_vector([0.1, 0.9, 0.0])
search = Elasticsearch::DSL::Search.new.knn("vec", packed, k: 1, num_candidates: 10)
client.search({:index => "vectors", :body => search})
```

Note: the standalone `_knn_search` endpoint was removed in Elasticsearch 9.0 and is not supported; use the `knn` option or a `retriever` of `_search`. For `semantic_text` fields and semantic queries, see "Inference and semantic search" above.

### Evaluating kNN recall (Elasticsearch 9.6+, experimental)

`knn_eval` compares the recall and cost of approximate kNN settings with a more thorough baseline. The field must use the `bbq_disk` index type, which needs an Enterprise or trial license.

```
client.knn_eval({:index => "vectors", :body => {
  "field" => "vec", "k" => 10,
  "query_source" => {"from" => "docs", "size" => 100},
  "knn_settings" => [{"visit_percentage" => 1}, {"visit_percentage" => 5}]
}})
```

### Reading vectors with the `fields` API (Elasticsearch 9.6+)

Elasticsearch 9.6 adds `array` and `binary` formats for `dense_vector` fields and lists this as a breaking change. `array`, the default, returns numbers; `binary` returns base64 strings:

```
client.search({:index => "vectors", :body => {
  "_source" => false,
  "fields" => [{"field" => "vec", "format" => "binary"}]
}})
```

## Query DSL

`Elasticsearch::DSL` builds search bodies in code (Elasticsearch 8.19 and 9.x). `Q` makes queries, `A` makes
aggregations, `R` makes retrievers and `Search` puts them together; pass it as the `:body` of `client.search`.

```crystal
alias Q = Elasticsearch::DSL::Q
alias A = Elasticsearch::DSL::A

search = Elasticsearch::DSL::Search.new
  .query(Q.match("title", "crystal") | Q.match_phrase("summary", "type safety"))
  .filter(Q.term("genre", "tech") & Q.range("year", gte: 2020))
  .exclude(Q.term("status", "draft"))
  .sort("-year", "_score")
  .source(["title", "year"])
  .from(0).size(10)
  .aggs("genres", A.terms("genre", size: 5).aggs("avg_price", A.avg("price")))
  .aggs("per_month", A.date_histogram("published_at", calendar_interval: "month"))

response = client.search({:index => "books", :body => search}).as(JSON::Any)

search.to_h    # Hash(String, JSON::Any)
search.to_json # the request body as a String
```

`filter` and `filters` take `Q` queries, `composite` takes named sources, and pipeline aggregations take the
`buckets_path` first:

```crystal
per_year = A.histogram("year", interval: 1)
  .aggs("sales", A.sum("price"))
  .aggs("running_total", A.cumulative_sum("sales"))

Elasticsearch::DSL::Search.new.size(0)
  .aggs("per_year", per_year)
  .aggs("best_year", A.max_bucket("per_year>sales"))
  .aggs("by_status", A.filters({draft: Q.term("status", "draft")}, other_bucket_key: "rest"))
  .aggs("pages", A.composite([{genre: A.terms("genre")}], size: 100))
```

- Queries (extra named arguments become query options, such as `boost:` or `operator:`):
  - General: `match_all`, `match_none`, `ids`, `raw(type, params)`
  - Compound: `bool` (`must`, `should`, `filter`, `must_not`), `constant_score(filter)`, `dis_max(queries)`,
    `boosting(positive:, negative:, negative_boost:)`, `function_score(query, functions:)`,
    `script_score(query, script:)`
  - Joining: `nested(path, query)`, `has_child(type, query)`, `has_parent(parent_type, query)`, `parent_id(type, id)`
  - Full text: `match`, `match_phrase`, `match_phrase_prefix`, `match_bool_prefix`, `multi_match`, `query_string`,
    `simple_query_string`, `combined_fields(query, fields)`, `kql(query)` (9.0+, preview before 9.1), `intervals(field, rule)`
  - Span: `span_term(field, value)`, `span_near(clauses, slop:, in_order:)`, `span_or(clauses)`,
    `span_not(include:, exclude:)`, `span_first(match, end:)`, `span_containing(big:, little:)`,
    `span_within(big:, little:)`, `span_multi(match)`, `span_field_masking(field, query)`
  - Term level: `term`, `terms`, `range`, `exists`, `prefix`, `wildcard`, `fuzzy`, `regexp`,
    `terms_set(field, terms)`, `bitmap_terms(field, value)` (9.6+)
  - Vector and semantic: `knn(field, query_vector)` (8.12+), `semantic(field, query)` and
    `sparse_vector(field, inference_id:, query:)` (both 8.15+), `dense_vector(field, query_vector)` (9.6+)
  - Geo: `geo_distance(field, location, distance:)`, `geo_bounding_box(field, box)`,
    `geo_shape(field, shape:, relation:)` (or `indexed_shape:`),
    `geo_grid(field, geohash:)` (or `geotile:`, `geohex:`)
  - Shape: `shape(field, shape:, relation:)` (or `indexed_shape:`)
  - Specialized: `more_like_this(like, fields:)`, `distance_feature(field, origin:, pivot:)`,
    `rank_feature(field)`, `script(script)`, `percolate(field, document:)` (or `documents:`), `pinned(organic, ids:)`
    (or `docs:`), `rule(organic, ruleset_ids:, match_criteria:)` (8.15+)
- `raw` builds any other query type, and combines with `&`, `|` and `~` like the rest:
  `Q.raw("wrapper", {query: "eyJtYXRjaF9hbGwiOnt9fQ=="})`.
- Aggregations, nested with `aggs(name, aggregation)`; extra named arguments become options:
  - Metrics: `avg`, `sum`, `min`, `max`, `cardinality`, `value_count`, `stats`, `extended_stats`, `percentiles`,
    `top_hits`, `top_metrics(metrics, sort:)`, `weighted_avg(value:, weight:)`, `percentile_ranks(field, values)`,
    `median_absolute_deviation`, `boxplot`, `string_stats`, `rate`, `roaring_bitmap` (9.6+), `geo_bounds`,
    `geo_centroid`, `geo_line(point:, sort:)` (Gold license or higher), `cartesian_bounds`, `cartesian_centroid`,
    `matrix_stats(fields)`, `t_test(a:, b:)`, `scripted_metric(map_script:, combine_script:, reduce_script:)`
    (not on Serverless).
  - Buckets: `terms`, `multi_terms(terms)`, `rare_terms`, `significant_terms`, `significant_text`,
    `categorize_text`, `date_histogram`, `auto_date_histogram`, `histogram`, `range`, `date_range`, `missing`,
    `filter`, `filters`, `nested`, `reverse_nested`, `global`, `composite`, `sampler`,
    `random_sampler(probability)`, `geohash_grid`, `geotile_grid`, `geohex_grid` (Gold license or higher),
    `geo_distance(field, origin:, ranges:)`, `ip_range(field, ranges)`, `ip_prefix(field, prefix_length:)`,
    `variable_width_histogram(field, buckets:)`, `adjacency_matrix(filters)`, `diversified_sampler`,
    `children(type)`, `parent(type)`, `frequent_item_sets(fields)`, `time_series` (technical preview).
  - Pipeline: `avg_bucket`, `sum_bucket`, `min_bucket`, `max_bucket`, `stats_bucket`, `percentiles_bucket`,
    `derivative`, `cumulative_sum`, `moving_fn(buckets_path, script, window:)`, `bucket_script`,
    `bucket_selector`, `bucket_sort`, `extended_stats_bucket`, `cumulative_cardinality`, `serial_diff`,
    `normalize(buckets_path, method:)`, `moving_percentiles(buckets_path, window:)`, `change_point` (GA 9.2+,
    preview or experimental before), `inference(buckets_path, model_id:)`,
    `bucket_correlation(buckets_path, function:)`, `bucket_count_ks_test`.
  - Any other type: `raw(type, params)`.
- `a & b` requires both, `a | b` at least one and `~a` excludes `a`, merging `bool` queries as
  elasticsearch-py's `Q` does. Unlike py, a `bool` is kept nested whenever merging it would change which documents
  match, or what its `boost` applies to.
- Calling `query`, `filter` or `exclude` again ANDs with what is there; `sort` replaces the earlier sort.
- Objects are immutable: every method returns a new one, so a base search can be shared and reused.
- Field names and values are JSON encoded, never spliced into the query. `match`, `match_phrase`,
  `match_phrase_prefix`, `match_bool_prefix`, `term`, `prefix`, `wildcard`, `fuzzy` and `regexp` raise `ArgumentError` for an object value, which would be read as query options. Some queries, such as `wildcard`,
  still give characters like `*` and `?` in the value their usual meaning.

`highlight` marks the matches, and `search_after` reads the next page, starting after the `sort` values of the last
hit. Sort on something unique, or use a point in time, so that no hit is skipped or repeated:

```crystal
search = Elasticsearch::DSL::Search.new
  .query(Q.match("title", "crystal"))
  .highlight("title", pre_tags: ["<b>"], post_tags: ["</b>"])
  .sort("-year", "isbn") # isbn: a unique keyword field
  .size(10)

hits = client.search({:index => "books", :body => search}).as(JSON::Any)["hits"]["hits"].as_a
hits.each { |hit| puts hit["highlight"]["title"] }

unless hits.empty?
  next_page = client.search({:index => "books", :body => search.search_after(hits.last["sort"])})
end
```

`Search` also has `post_filter`, `collapse`, `rescore`, `track_total_hits`, `min_score`, `fields`, `script_fields`,
`runtime_mappings`, `suggest`, `retriever` (Elasticsearch 8.14+) and `extra` for any other body field. Combinations
are not checked by the client: the server rejects `retriever` together with `query` (so also `filter` and
`exclude`), `knn`, `search_after`, `sort` or `rescore`, and accepts it with `min_score`.

### Retrievers

`R` builds the tree for `Search#retriever`, which also still takes a Hash or NamedTuple. A `filter:` takes `Q`
queries, and retrievers nest:

```crystal
alias R = Elasticsearch::DSL::R

text = R.standard(Q.match("title", "crystal"), filter: Q.term("genre", "tech"))
vector = R.knn("embedding", [0.1, 0.2, 0.3], k: 10, num_candidates: 100)

# Weighted entries of `rrf` need Elasticsearch 9.2+.
search = Elasticsearch::DSL::Search.new.retriever(R.rrf([text, {retriever: vector, weight: 2}], rank_window_size: 50))

R.linear([{retriever: text, weight: 2, normalizer: "minmax"}, {retriever: vector}])
R.rrf(query: "crystal", fields: ["title", "summary"]) # no sub-retrievers
```

Extra named arguments become retriever options (`filter:`, `min_score:`, `_name:`, `rank_window_size:`, ...). The
minimum versions are below. Some retrievers, such as `rrf`, also need a paid or trial license.

| Helper | Elasticsearch |
| --- | --- |
| `standard(query)`, `knn(field, query_vector)` (or `query_vector_builder:`) | 8.14+ |
| `rrf(retrievers)` | 8.14+; `weight` on an entry 9.2+ |
| `linear(retrievers)`, with `weight` and `normalizer` on an entry | 8.18+ |
| `rrf` and `linear` with `query:` and `fields:` | 8.19, 9.1+ |
| `text_similarity_reranker(retriever, field:, inference_text:)` | 8.15+ |
| `rescorer(retriever, rescore:)` | 8.18+ |
| `rule(retriever, ruleset_ids:, match_criteria:)` | 8.17+ |
| `pinned(retriever, ids:)` or `pinned(retriever, docs:)` | 8.19, 9.1+ |
| `diversify(retriever, type:, field:)` | 9.3+ (preview) |
| `raw(type, params)`, for anything else | |

Approximate kNN search (Elasticsearch 8.4+) can be combined with a query:

```crystal
search = Elasticsearch::DSL::Search.new
  .knn("embedding", [0.1, 0.2, 0.3], k: 10, num_candidates: 100, filter: Q.term("genre", "tech"))
```

## Bulk helper

`Elasticsearch::Helpers::BulkIndexer` builds the NDJSON `_bulk` body, sends it in chunks and inspects per-item results.

```crystal
actions = docs.map_with_index do |doc, i|
  Elasticsearch::Helpers::BulkAction.new("index", id: i.to_s, source: doc)
end

indexer = Elasticsearch::Helpers::BulkIndexer.new(client, index: "my_index", refresh: "true")
result = indexer.run(actions) # => BulkResult(success_count, errors)
```

Options: `chunk_size` (500 actions), `max_chunk_bytes` (100 MB), `refresh`, `pipeline`, `routing`, `timeout`, `wait_for_active_shards`, `require_alias`, `require_data_stream` (sent with each `_bulk` request when set), `raise_on_error` (true; raises `BulkIndexError` carrying `errors`, otherwise failed items are returned in `result.errors`), `max_retries` (0) with `initial_backoff` (2s) and `max_backoff` (600s), `retry_on_status` (`[429]`), `refresh_on_completion` (false), and `flush_interval` for `indexer.consume(channel)`, which reads a `Channel(BulkAction)` until it is closed and flushes partial chunks after the interval. Ops are `index`, `create`, `update` (source is e.g. `{"doc" => {...}}`) and `delete` (no source), each with an optional `routing:`.

Failed items with a status in `retry_on_status`, and whole requests that fail with one, are retried up to `max_retries` times. When the retries run out, items (and requests rejected with 429) are reported as failed items; a request that failed with any other status raises `BulkRequestError`. Retrying a status other than 429 may repeat a write that was already applied, for example creating duplicate documents when ids are generated:

```crystal
indexer = Elasticsearch::Helpers::BulkIndexer.new(client, index: "my_index",
  max_retries: 3, retry_on_status: [429, 503], refresh_on_completion: true)
```

`refresh_on_completion: true` refreshes the default `index` once, after the last chunk of `run` or `consume`, and raises `ArgumentError` without one. Give an index name instead of `true` to refresh that one. Nothing is refreshed when the run raises; other indices that actions name are not refreshed.

`BulkAction.new` also takes the per-item metadata of `_bulk` as named arguments. An option the op does not support raises `ArgumentError`:

| Option | Ops |
| --- | --- |
| `if_seq_no`, `if_primary_term` | `index`, `update`, `delete` |
| `version`, `version_type` | `index`, `delete` |
| `pipeline`, `require_alias` | `index`, `create`, `update` |
| `require_data_stream`, `dynamic_templates` (`Hash(String, String)`) | `index`, `create` |
| `retry_on_conflict` | `update` |

```crystal
Elasticsearch::Helpers::BulkAction.new("index", id: "1", source: doc, if_seq_no: 5, if_primary_term: 1)
```

Pass `if_seq_no` and `if_primary_term` together, not with `version`, and not with `retry_on_conflict` above 0. Pass `version` with `version_type: "external"` or `"external_gte"`. On `update`, `pipeline` only applies to the `upsert` document, not to a partial `doc` update.

A version conflict is a failed item with status 409, handled as described under `raise_on_error`.

Chunks are sent one at a time by default. Pass `concurrency` to have up to that many `_bulk` requests in flight:

```crystal
indexer = Elasticsearch::Helpers::BulkIndexer.new(client, index: "my_index", concurrency: 4)
```

- When all are busy, reading more actions waits, so memory is bounded by about `concurrency` chunks plus the one being filled.
- Above 1, chunk order is not guaranteed: actions on the same document may be applied out of order. Keep the default if their order matters.
- Every item is counted once, and retries and backoff apply to each chunk on its own. `result.errors` is in the order in which chunks finish.
- After a failure that raises (a failed item with `raise_on_error`, a `BulkRequestError` or a connection error), no new chunks are sent; those in flight finish, including their retries, then the first failure is raised to the caller.
- Each request uses one pooled connection, so keep the client's `:pool_size` (default 10, per node) at least `concurrency`, plus what other fibers need from the same client. Otherwise requests wait for a free connection.

Pass `on_success` and `on_flush` to get generated ids and to report progress:

```crystal
ids = [] of String
on_success = ->(action : Elasticsearch::Helpers::BulkAction, item : JSON::Any) do
  ids << item[action.op]["_id"].as_s
end
on_flush = ->(succeeded : Int32, failed : Int32) do
  puts "#{succeeded} succeeded, #{failed} failed"
end

indexer = Elasticsearch::Helpers::BulkIndexer.new(client, index: "my_index",
  on_success: on_success, on_flush: on_flush)
indexer.run(docs.map { |doc| Elasticsearch::Helpers::BulkAction.new("index", source: doc) })
```

- When a chunk is finished, retries included, `on_success` is called once for each of its successful items, then `on_flush` once with the totals so far.
- Both work with `run` and `consume`, and are only called from the fiber that called it, also with `concurrency` above 1. A slow callback delays the sending of further chunks.
- A chunk whose request fails gets no `on_flush`; `on_success` is still called for items accepted before a failed retry.
- An exception raised by a callback stops the run: no callback is called after it, and it is raised once the requests in flight have finished. Those chunks may still be applied.
- Without `on_success`, successful items are not kept.

## Vector store helper

`Elasticsearch::Helpers::VectorStore` stores texts with metadata in one index and searches them, with a pluggable retrieval strategy.

```crystal
# Wrap your embedding model. This toy one only shows the interface.
class MyEmbeddings
  include Elasticsearch::Helpers::EmbeddingService

  def embed_documents(texts : Array(String)) : Array(Array(Float64))
    texts.map { |text| embed_query(text) }
  end

  def embed_query(text : String) : Array(Float64)
    [text.size.to_f, 1.0, 0.5]
  end
end

store = Elasticsearch::Helpers::VectorStore.new(client, index: "docs",
  strategy: Elasticsearch::Helpers::DenseVectorStrategy.new,
  embedding_service: MyEmbeddings.new)

ids = store.add_texts(["a red fox", "a blue car"], metadata: [{"kind" => "animal"}, {"kind" => "vehicle"}])
hits = store.search("fox", k: 3, filter: {"term" => {"metadata.kind.keyword" => "animal"}})
hits.each { |hit| puts hit["_source"]["text_field"] }
store.delete(ids)
```

Strategies:

- `DenseVectorStrategy.new(similarity: "cosine", num_candidates: nil, hybrid: false, rank_constant: nil, rank_window_size: nil)`: approximate kNN. `hybrid: true` adds a BM25 match and fuses both with the `rrf` retriever (Elasticsearch 8.16+). RRF needs a paid or trial license; on a basic license the search raises `Elasticsearch::ApiError`.
- `DenseVectorScriptScoreStrategy.new(similarity: "cosine")`: exact kNN with a `script_score` query on an unindexed `dense_vector` field, with the same similarities as above. Choose it over `DenseVectorStrategy` for small or heavily filtered data sets: it has full recall, but scores every document that passes the filter, so it slows down as that number grows. The vector field name must not contain quotes or backslashes. With `dot_product`, use unit-length vectors: large products all score about 1 and lose their order.
- `BM25Strategy.new(k1: nil, b: nil)`: full-text search, no embedding service needed. Leave `k1` and `b` nil where custom similarities are not allowed.

- `SparseVectorStrategy.new(model_id: ".elser_model_2")`: sparse retrieval (ELSER by default) run by Elasticsearch, no embedding service needed. Before creating the index it checks that the model is deployed and creates (or replaces) the ingest pipeline `<model_id>_<text_field>_<vector_field>_sparse_embedding`, which the index uses as its `default_pipeline`. Searches use the `sparse_vector` query (Elasticsearch 8.15+).

### Models that run in Elasticsearch

`SparseVectorStrategy` and `ElasticsearchEmbeddings` run a model in the cluster. This needs a license that includes machine learning (platinum or trial), ML node capacity, and a model that you have already downloaded and deployed (see the [trained model APIs](https://www.elastic.co/guide/en/elasticsearch/reference/current/ml-df-trained-models-apis.html)); neither helper does that for you. `SparseVectorStrategy` raises `Elasticsearch::Error` when the model is not deployed.

`ElasticsearchEmbeddings` is an embedding service for the dense vector strategies. It sends all texts of a call in one `ml.infer_trained_model` request, so add large data sets in batches. `input_field` is the input name the model expects.

```crystal
sparse = Elasticsearch::Helpers::VectorStore.new(client, index: "sparse_docs",
  strategy: Elasticsearch::Helpers::SparseVectorStrategy.new)

dense = Elasticsearch::Helpers::VectorStore.new(client, index: "dense_docs",
  strategy: Elasticsearch::Helpers::DenseVectorStrategy.new,
  embedding_service: Elasticsearch::Helpers::ElasticsearchEmbeddings.new(client,
    model_id: ".multilingual-e5-small", input_field: "text_field"))
```

A custom strategy can override `before_index_creation(client, text_field, vector_field)` to set up what its index needs.

`add_texts(texts, metadata, ids)` creates the index with the strategy's mapping if it is absent; an existing index is used as it is, without checking its mapping. A document with an existing id is replaced. Rejected documents raise `Elasticsearch::Helpers::BulkIndexError`, and others may already be indexed by then, so pass your own ids if you need to retry safely. `delete(ids)` ignores unknown ids and returns how many documents were deleted.

`delete(filter:)` deletes every document that matches a query clause, or all clauses of an array, and returns how many were deleted, for example all chunks of one source:

```crystal
store.delete(filter: {"term" => {"metadata.source.keyword" => "a.pdf"}})
```

A nil or empty filter raises `ArgumentError`. It runs `delete_by_query`, and raises if Elasticsearch reports failures or a timeout; other matching documents may already be deleted by then. Pass `refresh: false` to skip the index refresh.

Metadata is stored under `metadata`, so filters use `metadata.<key>` (`.keyword` for exact string matches with the default dynamic mapping; see below to map fields yourself). Search hits leave the vector out of `_source`. Elasticsearch 9.2+ also excludes dense vectors from `_source` by default in newly created indices; request them with the `fields` option of `search` if you need them.

### Metadata mappings and index settings

`metadata_mappings` (field name to mapping) is added under `metadata` in the index mapping, and `index_settings` to the strategy's settings. A setting the strategy already sets, such as the `default_pipeline` of `SparseVectorStrategy`, raises `ArgumentError`. Both apply only when the store creates the index.

```crystal
store = Elasticsearch::Helpers::VectorStore.new(client, index: "docs",
  strategy: Elasticsearch::Helpers::BM25Strategy.new,
  metadata_mappings: {"kind" => {"type" => "keyword"}},
  index_settings: {"number_of_shards" => 2})
store.search("fox", filter: {"term" => {"metadata.kind" => "animal"}})
```

### Precomputed vectors

With a dense vector strategy, pass `vectors` (one per text, of equal length) to `add_texts` and `query_vector` to `search`; nothing is embedded, so `embedding_service` can be left out. Hybrid search still needs the query text too. BM25 and sparse strategies reject vectors.

```crystal
store = Elasticsearch::Helpers::VectorStore.new(client, index: "docs",
  strategy: Elasticsearch::Helpers::DenseVectorStrategy.new)
store.add_texts(["a red fox"], vectors: [[0.1, 0.9]])
store.search(query_vector: [0.2, 0.8], k: 3)
```

### Maximal marginal relevance search

`max_marginal_relevance_search` avoids near-duplicate results. It fetches the `num_candidates` best hits with their vectors, then picks up to `k` of them in the client, weighing similarity to the query against similarity to the hits already picked. `lambda_mult` is between 0 (most diverse) and 1 (most relevant), and similarity is always cosine, whatever the index uses. It needs a dense vector strategy. A strategy's own `num_candidates` must be at least the search's.

```crystal
store.max_marginal_relevance_search("fox", k: 4, num_candidates: 20, lambda_mult: 0.5)
```

`Elasticsearch::Helpers.maximal_marginal_relevance(query_vector, vectors, k, lambda_mult)` is the selection on its own and returns positions in `vectors`.

## Multi search helper

`Elasticsearch::Helpers::MSearch` collects single searches made by concurrent fibers and sends them
as one `_msearch` request. `search(header, body)` blocks the calling fiber until its own response
arrives, so call it from several fibers to get batches.

```crystal
msearch = Elasticsearch::Helpers::MSearch.new(client, index: "my_index", operations: 5,
  flush_interval: 500.milliseconds, max_retries: 3)
done = Channel(Nil).new

["foo", "bar"].each do |title|
  spawn do
    response = msearch.search({} of String => String, {"query" => {"match" => {"title" => title}}})
    puts response["hits"]["hits"]
  rescue ex : Elasticsearch::ApiError
    puts "search for #{title} failed: #{ex.status}"
  ensure
    done.send(nil)
  end
end

2.times { done.receive }
msearch.close
```

A batch is sent when `operations` searches (5) are waiting, `flush_interval` (500ms) after the
oldest one arrived, or on `close`. A failed search raises `MSearchItemError` (an `ApiError`) for
its caller only; if the whole request fails, every caller in the batch gets that error. The
exception is a 4xx other than 401, 403 or 429 (such as 400 or 413) on a request holding several
searches: each is then sent again on its own, so only the searches that still fail get an error. After
`close`, `search` raises `MSearchClosedError`. Searches rejected with HTTP 429 are retried up to
`max_retries` (0) times, with `initial_backoff` (2s) doubling up to `max_backoff` (600s). Batches
are sent one at a time, so a backoff delays the searches queued behind it.

A stalled request likewise blocks the searches behind it and `close`, so set a timeout, for example
by passing `client.with_options(request_timeout: 30)` to the helper. Every search is sent with that
client's credentials: with per-user API keys or run-as headers, use one helper per client.

## Iterating over all documents

`Elasticsearch::Helpers.each_hit` yields every hit of a search, using a point in time (PIT)
and `search_after` (Elasticsearch 7.12+). The PIT is closed when the loop ends, also if the
block raises or breaks.

```crystal
query = {"term" => {"status" => "published"}}
Elasticsearch::Helpers.each_hit(client, index: "my_index", query: query, size: 1000, keep_alive: "1m") do |hit|
  puts hit["_source"]
end

# without a block it returns a lazy Iterator(JSON::Any)
hits = Elasticsearch::Helpers.each_hit(client, index: "my_index", sort: [{"created_at" => "asc"}])
begin
  first_ten = hits.first(10).to_a
ensure
  hits.close # only needed when you stop before the last hit
end

# scroll-based alternative; the scroll is always cleared, and a failed shard raises ScanError
Elasticsearch::Helpers.scan(client, index: "my_index") { |hit| puts hit["_id"] }
```

`keep_alive` (and `scroll` for `scan`) only has to cover the time spent processing one page.

## Reindexing documents

`Elasticsearch::Helpers.reindex` copies documents through the client (scroll to read, bulk to write),
optionally into another cluster with `target_client`. Unlike the `_reindex` API it needs no
`reindex.remote.whitelist`. It works with Elasticsearch 7.x, 8.x and 9.x.

```crystal
result = Elasticsearch::Helpers.reindex(client, "my_index", "my_index_copy",
  query: {"term" => {"status" => "published"}}, # a query clause; all documents when omitted
  target_client: other_client)                  # omit to copy within the same cluster
result.success_count
```

`_id` and routing are preserved (`preserve_routing: false` drops routing). Mappings and settings are
not copied, so create the target index first. Documents without `_source` raise `ArgumentError`.
Vector fields (`dense_vector` and others) are copied, although Elasticsearch 9.2+ leaves them out of
`_source` by default: `reindex` reads the source cluster's version with `client.info` and, from 9.1 or
on serverless, sends `_source.exclude_vectors: false`. If `info` does not tell the version (an API key
without the `monitor` cluster privilege gets 403), the option is sent and, when the server rejects it
as unknown, the search is repeated without it. The stored embeddings of `semantic_text` fields
(`_inference_fields`) are not copied: the target runs inference again, as `_reindex` does by default,
so it may use another inference endpoint. Indices in the legacy `semantic_text` format keep the
embeddings inside the field itself, so those are copied as they are.

With several source indices, documents that share an `_id` overwrite each other under the default
`op_type`, and `success_count` counts each of them. Documents pass through `JSON::Any`, so an
`unsigned_long` above the `Int64` maximum raises `JSON::ParseException` and stops the copy, and
decimals beyond `Float64` precision are rounded.

Options: `chunk_size` (500), `scroll` (`"5m"`), `op_type` (`"index"` overwrites; `"create"` reports
existing ids as 409 errors, and is required for data streams), `raise_on_error` (true) and
`max_retries` (0, for 429 rejections).

Failures are handled as by the bulk helper: by default the first chunk with a failed item raises
`BulkIndexError`; with `raise_on_error: false` the copy continues and failed items are in
`result.errors`. Failed requests and shards always raise. The copy is not atomic, so documents
written before a failure remain in the target. The scroll is cleared in every case.

## Common query parameters

A list-valued query parameter can be given as an Array or a comma-separated String: `expand_wildcards: ["open", "closed"]` is sent as `expand_wildcards=open,closed`. Parameters whose name ends in `[]` (Prometheus `match[]`) are sent once per value. For other parameters, an empty Array or one with a blank element raises `ArgumentError`.

A `:body` can be a Hash (or anything with `to_json`), which is encoded as JSON, or a String that already holds JSON, such as the contents of a file, which is sent unchanged.

Every API accepts these arguments without raising `ArgumentError`:

- `:error_trace`: include the stack trace in error responses
- `:filter_path`: filter the JSON response
- `:human`: return values in a human readable format
- `:pretty`: pretty-print the response
- `:format`: response format, such as `json` or `yaml` (used by the `cat` and `sql` APIs, among others)

```crystal
client.search({:index => "test_index", :error_trace => true, :filter_path => "hits.hits"})
```

`info`, `ping`, `clear_scroll`, `close_point_in_time`, `indices.put_template`, `indices.create_from`,
`indices.migrate_reindex`, `indices.get_migrate_reindex_status` and `indices.cancel_migrate_reindex`
currently accept these arguments but do not send them to Elasticsearch.

## API namespaces

Besides the top-level document and search actions, the following namespaces are available on the client:
`autoscaling`, `cat`, `ccr`, `cluster`, `connector`, `dangling_indices`, `encryption`, `enrich`, `eql`, `fleet`, `graph`, `indices`, `ingest`, `logstash`, `nodes`, `prometheus` (tech preview), `query_rules`, `search_application`, `shutdown`, `simulate`, `snapshot`, `streams`, `ssl`, `synonyms`, `tasks`, `searchable_snapshots`, `text_structure`, `transform`, `watcher`.

### Dangling indices and cluster resolution

`client.dangling_indices` lists index data that is on disk but missing from the cluster state, and imports or deletes it.
Import and delete raise `ArgumentError` unless `:accept_data_loss` is exactly `true`.
`client.indices.resolve_cluster` (8.13+) shows which clusters a cross-cluster index expression would hit.

```crystal
client.dangling_indices.list_dangling_indices
client.dangling_indices.import_dangling_index({:index_uuid => "zmM4e0JtBkeUjiHD-MihPQ", :accept_data_loss => true})
client.dangling_indices.delete_dangling_index({:index_uuid => "zmM4e0JtBkeUjiHD-MihPQ", :accept_data_loss => true})
client.indices.resolve_cluster({:name => "my-index-*,*:my-index-*"})
```

### Autoscaling

`client.autoscaling` (Elasticsearch 7.11+) has `put_autoscaling_policy`, `get_autoscaling_policy`,
`delete_autoscaling_policy` and `get_autoscaling_capacity`. These APIs are intended for Elastic Cloud/ECK
(and ECE); direct use is not supported by Elastic. They need a trial or Enterprise license.

```
client.autoscaling.put_autoscaling_policy({:name => "my-policy", :body => {"roles" => [] of String, "deciders" => {"fixed" => {} of String => String}}})
client.autoscaling.get_autoscaling_capacity
```

### Cross-cluster replication

`client.ccr` replicates indices from a remote cluster. It needs a trial, platinum or higher license and a
configured remote cluster. It covers follower indices (`follow`, `pause_follow`, `resume_follow`, `unfollow`,
`follow_info`, `follow_stats`, `forget_follower`), auto-follow patterns (`put_auto_follow_pattern`,
`get_auto_follow_pattern`, `delete_auto_follow_pattern`, `pause_auto_follow_pattern`,
`resume_auto_follow_pattern`) and `stats`.

```crystal
client.ccr.follow({:index => "follower", :body => {"remote_cluster" => "leader", "leader_index" => "logs"}})
client.ccr.put_auto_follow_pattern({:name => "logs", :body => {"remote_cluster" => "leader", "leader_index_patterns" => ["logs-*"]}})
client.ccr.stats
```

### Fleet

`client.fleet` has `global_checkpoints` (Elasticsearch 7.13+), and `search` and `msearch` (7.16+, experimental).
Each takes a single index (optional for `msearch`). `search` and `msearch` can wait until checkpoints, one per
shard, are visible for search: `search` takes `:wait_for_checkpoints`, while `msearch` takes
`wait_for_checkpoints` in the header of each search.

```
response = client.fleet.global_checkpoints({:index => "my-index"}).as(JSON::Any)
checkpoints = response["global_checkpoints"].as_a.map(&.as_i64)
client.fleet.search({:index => "my-index", :wait_for_checkpoints => checkpoints})
client.fleet.msearch({:index => "my-index", :body => [{"wait_for_checkpoints" => checkpoints}, {"size" => 1}]})
```

### Graph and text structure

```
# needs a Platinum or trial license
client.graph.explore({:index => "clicks", :body => {"vertices" => [{"field" => "product"}]}})

# a String body is sent unchanged, an Array as NDJSON
client.text_structure.find_structure({:body => "name,age\nalice,30\nbob,41\n"})
client.text_structure.find_field_structure({:index => "logs", :field => "message"})  # 8.15+
client.text_structure.find_message_structure({:body => {"messages" => ["2024-01-01T10:00:00Z INFO up", "2024-01-01T10:00:01Z INFO ready"]}})  # 8.15+
client.text_structure.test_grok_pattern({:body => {"grok_pattern" => "Hello %{WORD:name}", "text" => ["Hello world"]}})  # 8.13+
```

### Node shutdown

`client.shutdown` (Elasticsearch 7.13+) has `put_node`, `get_node` and `delete_node`. Elasticsearch documents these APIs as
meant for Elastic's orchestration products, and may require operator privileges. They take node IDs, not names or `_local`,
and `put_node` does not stop the node.

```
client.shutdown.put_node({:node_id => node_id, :body => {"type" => "restart", "reason" => "upgrade"}})
client.shutdown.get_node({:node_id => node_id})
client.shutdown.delete_node({:node_id => node_id}) # records are never removed automatically
```

### Prometheus-compatible queries (tech preview)

`client.prometheus` is in technical preview in Elasticsearch and subject to change upstream. It has
`query`, `query_range`, `series`, `labels` and `label_values` (9.4+), and `metadata` and `status_buildinfo`
(9.5+). Only time series (TSDS) indices are searched, `metrics-*` unless `:index` is given.

```
client.prometheus.query({:query => "cpu_usage", :index => "metrics-generic.prometheus-*"})
client.prometheus.query_range({:query => "cpu_usage", :start => "2026-01-01T00:00:00Z", :end => "2026-01-01T01:00:00Z", :step => "1m"})
client.prometheus.series({:"match[]" => ["cpu_usage", "memory_usage"]})
client.prometheus.label_values({:name => "host"})

# A :body sends a form-encoded POST, for long queries (9.5+, authenticated TLS connections only)
client.prometheus.query({:body => {"query" => "cpu_usage"}})
```

### Streams (experimental)

`client.streams` (Elasticsearch 9.1+) has `logs_enable`, `logs_disable` and `status`. `:name` is `logs.otel`
or `logs.ecs` on 9.4+, and `logs` on 9.1 to 9.3. Enabling changes cluster-wide behaviour: while a stream is
enabled, Elasticsearch restricts writes to indices named `<name>.*`. 9.1.x releases serve these APIs only
with the `logs_stream` feature flag.

```
client.streams.logs_enable({:name => "logs.otel"})
client.streams.status
client.streams.logs_disable({:name => "logs.otel"})
```

### Connectors

`client.connector` (Elasticsearch 8.12+; beta, `check_in` and `last_sync` experimental) has `put`, `post`, `get`,
`list`, `delete`, `check_in` and `last_sync`. `last_sync` is meant for connector services (private in the
Elasticsearch specification). On 9.x `delete` only marks the connector as deleted unless `:hard` is `true`;
on 8.x it always deletes permanently. `:hard` and `:include_deleted` are 9.0+.

Single fields are changed with the `update_*` methods, each taking `:connector_id` and `:body`:
`update_api_key_id`, `update_configuration`, `update_filtering`, `update_index_name`, `update_name`, `update_native`,
`update_pipeline`, `update_scheduling` and `update_service_type` (beta), and `update_error`, `update_features`,
`update_filtering_validation`, `update_status` and `update_active_filtering` (experimental; the last takes no
`:body`). Some need a release newer than 8.12 (up to 8.15); each method's doc comment gives its minimum.

```
client.connector.put({:connector_id => "my-connector", :body => {"index_name" => "search-docs", "service_type" => "google_drive"}})
client.connector.get({:connector_id => "my-connector"})
client.connector.list({:service_type => ["google_drive"], :size => 10})
client.connector.check_in({:connector_id => "my-connector"})
client.connector.update_name({:connector_id => "my-connector", :body => {"name" => "Docs"}})
client.connector.delete({:connector_id => "my-connector", :delete_sync_jobs => true})
```

Sync jobs: `sync_job_post`, `sync_job_get`, `sync_job_list`, `sync_job_cancel` and `sync_job_delete` (beta), and
`sync_job_check_in`, `sync_job_claim` (8.15+), `sync_job_error` and `sync_job_update_stats` (experimental, meant for
connector services). A connector needs `index_name` and `service_type` before a job can be posted for it.

```
job = client.connector.sync_job_post({:body => {"id" => "my-connector", "job_type" => "full"}}).as(JSON::Any)
client.connector.sync_job_get({:connector_sync_job_id => job["id"].as_s})
client.connector.sync_job_list({:connector_id => "my-connector", :status => "pending"})
client.connector.sync_job_cancel({:connector_sync_job_id => job["id"].as_s})
client.connector.sync_job_delete({:connector_sync_job_id => job["id"].as_s})
```

### Watcher

`client.watcher` needs a trial or paid license. It has `put_watch`, `get_watch`, `delete_watch`, `execute_watch`,
`ack_watch`, `activate_watch`, `deactivate_watch` and `query_watches`, and for the service `start`, `stop`, `stats`,
`get_settings` and `update_settings`.

```
watch = {
  "trigger" => {"schedule" => {"interval" => "1h"}},
  "input"   => {"simple" => {"message" => "hello"}},
  "actions" => {"log" => {"logging" => {"text" => "{{ctx.payload.message}}"}}},
}
client.watcher.put_watch({:id => "hello", :body => watch})
client.watcher.execute_watch({:id => "hello"})
client.watcher.stats({:metric => "current_watches"})
```

### Synonym sets

`client.synonyms` (Elasticsearch 8.10+) has `put_synonym`, `get_synonym`, `delete_synonym` and `get_synonyms_sets`,
and `put_synonym_rule`, `get_synonym_rule` and `delete_synonym_rule` for single rules.
`put_synonym` replaces the whole set unless `:append` is `true` (9.5+).
To use a set, name it as `synonyms_set` in a `synonym_graph` token filter, with `updateable: true`, in a search analyzer.

```
client.synonyms.put_synonym({:id => "my-set", :body => {"synonyms_set" => [{"id" => "tv", "synonyms" => "tv, television"}]}})
client.synonyms.get_synonym({:id => "my-set", :size => 100})
client.synonyms.put_synonym_rule({:set_id => "my-set", :rule_id => "pc", :body => {"synonyms" => "pc, computer"}})
client.synonyms.delete_synonym_rule({:set_id => "my-set", :rule_id => "pc"})
```

### Transforms

`client.transform` has `put_transform`, `get_transform`, `update_transform`, `delete_transform`, `preview_transform`, `start_transform`, `stop_transform`, `reset_transform`,
`schedule_now_transform` and `get_transform_stats`.

```crystal
definition = {
  "source" => {"index" => "orders"},
  "dest"   => {"index" => "orders_by_customer"},
  "pivot"  => {
    "group_by"     => {"customer" => {"terms" => {"field" => "customer"}}},
    "aggregations" => {"total" => {"sum" => {"field" => "price"}}},
  },
}
client.transform.preview_transform({:body => definition})
client.transform.put_transform({:transform_id => "orders-by-customer", :body => definition})
client.transform.get_transform({:transform_id => "orders-by-customer"})
client.transform.start_transform({:transform_id => "orders-by-customer"})
client.transform.get_transform_stats({:transform_id => "orders-by-customer"})
client.transform.stop_transform({:transform_id => "orders-by-customer", :wait_for_completion => true})
client.transform.delete_transform({:transform_id => "orders-by-customer"})
```

For cluster administration, `client.transform` also has `get_node_stats`, `upgrade_transforms` and `set_upgrade_mode`.
`set_upgrade_mode({:enabled => true})` pauses all transform tasks on the cluster until called with `:enabled => false`.

### Encryption (experimental, destructive)

Elasticsearch 9.5+ only. `client.encryption.reset` destroys the project encryption key and generates a new one.
**All data encrypted under the old key becomes permanently unrecoverable.** It is the recovery path for a key that
can no longer be accessed. The client raises `ArgumentError`, without sending a request, unless
`:accept_data_loss` is exactly `true`. `:master_timeout` and `:timeout` are also accepted.

```
client.encryption.reset({:accept_data_loss => true}) # POST /_encryption/_reset
```

### Ingest and simulate

`client.ingest.processor_grok` lists the built-in grok patterns and `client.ingest.geo_ip_stats` returns GeoIP
download statistics. `client.simulate.ingest` (Elasticsearch 8.12+) runs pipelines against sample documents without
indexing them; `:index`, `:pipeline` and `:merge_type` are optional.

```
client.simulate.ingest({:pipeline => "my-pipeline", :body => {
  "docs"                   => [{"_index" => "my_index", "_source" => {"a" => "b"}}],
  "pipeline_substitutions" => {"my-pipeline" => {"processors" => [{"set" => {"field" => "foo", "value" => "bar"}}]}},
}})
```

The database configurations used by the `geoip` and `ip_location` processors (`geoip`: Elasticsearch 8.15+; `ip_location`: 8.16+; and 9.x) are
managed with `client.ingest.put_geoip_database`, `get_geoip_database`, `delete_geoip_database`,
`put_ip_location_database`, `get_ip_location_database` and `delete_ip_location_database`. `:id` is required except
on `get`; `get` and `delete` also take several ids. The downloads need a MaxMind or IPinfo account.

```crystal
client.ingest.put_geoip_database({:id => "my-city-db", :body => {
  "name"    => "GeoLite2-City",
  "maxmind" => {"account_id" => ENV["MAXMIND_ACCOUNT_ID"]},
}})
client.ingest.get_geoip_database
client.ingest.delete_geoip_database({:id => "my-city-db"})
```

### Search applications

A search application (Elasticsearch 8.8+ and 9.x; beta, needs a Platinum or trial license) puts a search
template behind a named endpoint. `put`, `get`, `delete`, `list`, `search` and `render_query` (8.9+) are
supported. The behavioral analytics APIs are deprecated in 9.x and are not provided.

```crystal
client.search_application.put({:name => "my-app", :body => {
  "indices"  => ["my-index"],
  "template" => {"script" => {
    "source" => %({"query": {"match": {"title": "{{q}}"}}}),
    "params" => {"q" => "crystal"},
  }},
}})
client.search_application.render_query({:name => "my-app", :body => {"params" => {"q" => "shards"}}})
client.search_application.search({:name => "my-app", :body => {"params" => {"q" => "shards"}}})
client.search_application.list({:q => "my-*", :size => 10})
client.search_application.delete({:name => "my-app"})
```

### Query rules

Query rules pin or exclude documents when the criteria of a search match. `client.query_rules` has `put_ruleset`,
`get_ruleset`, `delete_ruleset` and `list_rulesets` (Elasticsearch 8.10+ and 9.x), `put_rule`, `get_rule` and
`delete_rule` (8.15+) and `test` (8.16+). They need an Enterprise or trial license (Platinum before 8.15).

```
client.query_rules.put_ruleset({:ruleset_id => "promos", :body => {"rules" => [{
  "rule_id"  => "pin-crystal",
  "type"     => "pinned",
  "criteria" => [{"type" => "exact", "metadata" => "user_query", "values" => ["crystal"]}],
  "actions"  => {"ids" => ["1"]},
}]}})

# ES >= 8.16 / 9.x: apply the ruleset to a search with the `rule` retriever
client.search({:index => "my_index", :body => {"retriever" => {"rule" => {
  "ruleset_ids"    => ["promos"],
  "match_criteria" => {"user_query" => "crystal"},
  "retriever"      => {"standard" => {"query" => {"match" => {"title" => "crystal"}}}},
}}}})

client.query_rules.delete_ruleset({:ruleset_id => "promos"})
```

### Enrich policies

`client.enrich` has `put_policy`, `get_policy`, `delete_policy`, `execute_policy` and `stats`. Execute a policy
before using it in an `enrich` ingest processor, and delete the pipelines that use it before deleting it.

```
client.enrich.put_policy({:name => "users-policy", :body => {
  "match" => {"indices" => "users", "match_field" => "email", "enrich_fields" => ["first_name"]},
}})
client.enrich.execute_policy({:name => "users-policy", :wait_for_completion => true})

client.ingest.put_pipeline({:id => "add-user", :body => {"processors" => [
  {"enrich" => {"policy_name" => "users-policy", "field" => "email", "target_field" => "user"}},
]}})
```

### Logstash pipelines and SSL certificates

`client.logstash` (Elasticsearch 7.12+) manages the pipelines used by Logstash centralized pipeline management:
`put_pipeline`, `get_pipeline` and `delete_pipeline`. `client.ssl.certificates` lists the certificates used for TLS.

```
client.logstash.put_pipeline({:id => "my-pipeline", :body => {
  "description" => "example", "last_modified" => "2026-01-01T00:00:00.000Z",
  "pipeline" => "input { stdin {} } output { stdout {} }",
  "pipeline_metadata" => {"type" => "logstash_pipeline", "version" => "1"},
  "pipeline_settings" => {"pipeline.workers" => 1}, "username" => "elastic",
}})
client.logstash.get_pipeline({:id => "my-pipeline"}) # omit :id for all pipelines
client.logstash.delete_pipeline({:id => "my-pipeline"})
client.ssl.certificates
```

### Snapshot and restore

`client.snapshot` has `create_repository`, `get_repository`, `verify_repository`, `delete_repository`,
`cleanup_repository`, `repository_analyze`, `repository_verify_integrity`, `create`, `clone`, `get`,
`status`, `restore` and `delete`.

```
client.snapshot.clone({:repository => "backups", :snapshot => "snap1", :target_snapshot => "snap1-copy",
                       :body => {"indices" => "my_index"}})
client.snapshot.get({:repository => "backups", :snapshot => "_all", :sort => "name", :size => 10})
client.snapshot.cleanup_repository({:repository => "backups"})
client.snapshot.repository_analyze({:repository => "backups", :blob_count => 10, :max_blob_size => "1mb", :timeout => "120s"})
# Elasticsearch 9.x only (technical preview)
client.snapshot.repository_verify_integrity({:repository => "backups"})
```

### Snapshot lifecycle management

`client.slm` has `put_lifecycle`, `get_lifecycle`, `delete_lifecycle`, `execute_lifecycle`,
`execute_retention`, `get_stats`, `get_status`, `start` and `stop`.

```
# the location must be under a directory listed in the cluster's path.repo setting
client.snapshot.create_repository({:repository => "backups", :body => {"type" => "fs", "settings" => {"location" => "/tmp/backups"}}})
client.slm.put_lifecycle({:policy_id => "nightly", :body => {
  "schedule"   => "0 30 1 * * ?",
  "name"       => "<nightly-{now/d}>",
  "repository" => "backups",
  "retention"  => {"expire_after" => "30d"},
}})
client.slm.execute_lifecycle({:policy_id => "nightly"}) # take a snapshot now
client.slm.execute_retention                            # delete expired snapshots now
```

### Searchable snapshots

`client.searchable_snapshots` has `mount`, `stats`, `cache_stats` and `clear_cache`. They need an
Enterprise or trial license.

```
client.searchable_snapshots.mount({:repository => "backups", :snapshot => "snap1", :storage => "full_copy",
                                   :wait_for_completion => true, :body => {"index" => "my_index"}})
client.searchable_snapshots.stats({:index => "my_index"})
client.searchable_snapshots.clear_cache({:index => "my_index"})
```

### EQL (Event Query Language)

Supported on Elasticsearch 8.19.x and 9.x.

```
# synchronous search (GET /{index}/_eql/search)
client.eql.search({:index => "events", :body => {"query" => "process where process.name == \"cmd.exe\""}})

# async search: ask for an id, then get / get_status / delete it
resp = JSON.parse(client.eql.search({:index => "events", :wait_for_completion_timeout => "0s", :keep_on_completion => "true", :body => {"query" => "any where true"}}).to_s)
id = resp["id"].as_s
client.eql.get({:id => id})          # GET    /_eql/search/{id}
client.eql.get_status({:id => id})   # GET    /_eql/search/status/{id}
client.eql.delete({:id => id})       # DELETE /_eql/search/{id}
```


## Supported APIs

In addition to the core, `cat`, `cluster`, `indices`, `ingest`, `nodes`, `snapshot` and `tasks` APIs:

- `sql`: `query`, `clear_cursor`, `translate`, `get_async`, `get_async_status`, `delete_async`

```
client.sql.query({:body => {"query" => "SELECT * FROM my_index", "fetch_size" => 10}})

# formats other than json (csv, txt, tsv) return the raw body String
client.sql.query({:format => "csv", :body => {"query" => "SELECT * FROM my_index"}})
```

## Elasticsearch 8.x / 9.x compatibility mode

Set `:compatibility_version` to the major version of your server to send versioned media types
(`application/vnd.elasticsearch+json; compatible-with=8`) in the `Accept` header, and in `Content-Type` for requests with
a body (on any method, including a DELETE that carries one). `Accept` is always the JSON type; `bulk` sends `Content-Type: application/vnd.elasticsearch+x-ndjson; compatible-with=N`. Responses with
`application/vnd.elasticsearch+json` are parsed as JSON.

```
client = Elasticsearch::API::Client.new({:host => "localhost", :port => 9200, :compatibility_version => 8})
```

When `:compatibility_version` is set, the first successful response must carry `X-Elastic-Product: Elasticsearch`,
otherwise `Elasticsearch::UnsupportedProductError` is raised. Pass `:verify_product => 0` to disable this check, or
`:verify_product => 1` to enable it without compatibility mode (needs Elasticsearch 7.14+). Without these settings,
behaviour is unchanged.
## Data stream lifecycle

```
client.indices.put_data_lifecycle({:name => "my-stream", :body => {"data_retention" => "7d"}})  # PUT /_data_stream/{name}/_lifecycle
client.indices.get_data_lifecycle({:name => "my-stream"})      # GET /_data_stream/{name}/_lifecycle
client.indices.delete_data_lifecycle({:name => "my-stream"})   # DELETE /_data_stream/{name}/_lifecycle
client.indices.explain_data_lifecycle({:index => ".ds-my-stream-2024.01.01-000001"})  # GET /{index}/_lifecycle/explain
client.indices.get_data_lifecycle_stats                        # GET /_lifecycle/stats
```

## Additional root-level APIs

```crystal
# Field capabilities (ES 7.x, 8.x, 9.x)
client.field_caps({:index => "myindex", :fields => "*"})

# Terms enumeration / autocomplete (ES 7.14+)
client.terms_enum({:index => "myindex", :body => {"field" => "tags", "string" => "ki"}})

# Cluster health report (ES 8.7+)
client.health_report({:feature => "disk", :verbose => false})

# Ranking evaluation
client.rank_eval({:index => "myindex", :body => {
  "requests" => [{"id" => "q1", "request" => {"query" => {"match" => {"title" => "foo"}}},
                  "ratings" => [{"_index" => "myindex", "_id" => "1", "rating" => 1}]}],
  "metric" => {"precision" => {"k" => 10}}
}})

# Vector tile of a geo_point or geo_shape field: binary, returned as a raw String
tile = client.search_mvt({:index => "museums", :field => "location", :zoom => 13, :x => 4207, :y => 2692}).as(String)
File.write("tile.mvt", tile.to_slice)

# Painless: run a script (experimental), list script contexts and languages
client.scripts_painless_execute({:body => {"script" => {"source" => "1 + 1"}}})
client.get_script_context
client.get_script_languages
```

## Authentication

Credentials are sent in the `Authorization` header. Only one auth option can be set at a time, otherwise an `ArgumentError` is raised.

```crystal
# API key (already encoded, as returned by Elasticsearch)
client = Elasticsearch::API::Client.new({:host => "localhost", :port => 9200, :api_key => "VnVhQ2ZHY0JDZGJrUW0tZTVhT3g6dWkybHAyYXhUTm1zeWFrdzl0dk5udw=="})

# API key id and key; the client base64-encodes "id:api_key"
client = Elasticsearch::API::Client.new({:host => "localhost", :port => 9200, :api_key_id => "VuaCfGcBCdbkQm-e5aOx", :api_key => "ui2lp2axTNmsyakw9tvNnw"})

# Bearer token (service account or OAuth token)
client = Elasticsearch::API::Client.new({:host => "localhost", :port => 9200, :bearer_token => "my-token"})

# Elastic Cloud ID: host and port are decoded from it and https is always used.
# Do not combine with :host.
client = Elasticsearch::API::Client.new({:cloud_id => "name:YmFyLmNsb3VkLmVzLmlvJGFiYzEyMyQ0NTY3ODk="})
```

A port in the Cloud ID (`host:9243$es_uuid$kibana_uuid`) is honoured, otherwise 443 is used. Combine `:cloud_id` with `:api_key` for Elastic Cloud.

When credentials are set the client uses https by default (`:scheme => "https"`). Sending them over plain http raises `ArgumentError` unless you set `:scheme => "http"` and `:allow_insecure_auth => true` explicitly. `inspect`, `to_s` and `client.settings` redact `:api_key`, `:bearer_token`, `:password`, the values of `:headers` and credentials in a `:url`.

### Short-lived tokens

For OAuth access tokens or JWTs that expire, pass a `:token_provider` instead of `:bearer_token`. Its `token` method is called once for each request (retries of that request reuse the value), and for each [sniff](#sniffing) request, and sent as `Authorization: Bearer <token>`. It must be **fiber-safe**: one provider is shared by every fiber using the client, its namespaces and `with_options` children. This one caches the token until shortly before it expires:

```crystal
class CachingTokenProvider < Elasticsearch::TokenProvider
  @token = ""
  @expires_at = Time.utc
  @lock = Mutex.new

  # The block fetches a new token from your identity provider, with its lifetime.
  def initialize(&@fetch : -> {String, Time::Span})
  end

  def token : String
    # The lock also makes concurrent requests wait for one refresh instead of each fetching.
    @lock.synchronize do
      if Time.utc >= @expires_at - 30.seconds
        @token, lifetime = @fetch.call
        @expires_at = Time.utc + lifetime
      end
      @token
    end
  end
end

provider = CachingTokenProvider.new do
  # Replace with a call to your identity provider.
  {ENV["ES_ACCESS_TOKEN"], 5.minutes}
end
client = Elasticsearch::API::Client.new({:host => "localhost", :port => 9200, :token_provider => provider})
```

A token provider counts as a credential, so the https rules above apply. It cannot be combined with `:bearer_token`, `:api_key`, `:user` or an `Authorization` entry in `:headers`; `with_options(api_key: ...)`, `with_options(bearer_token: ...)` and `with_options(user: ..., password: ...)` replace it in the child client. If `token` raises, or returns an empty or blank string, the call raises and nothing is sent. A request rejected with 401 is not retried with a new token. A sniff whose token cannot be had keeps the current nodes.

## Error handling

Responses with a 4xx/5xx status raise a typed error instead of being returned as a normal result:

| Status | Error |
| --- | --- |
| 400 | `Elasticsearch::BadRequestError` |
| 401 | `Elasticsearch::AuthenticationError` |
| 403 | `Elasticsearch::AuthorizationError` |
| 404 | `Elasticsearch::NotFoundError` |
| 409 | `Elasticsearch::ConflictError` |
| other 4xx/5xx | `Elasticsearch::ApiError` |

All of these inherit from `Elasticsearch::ApiError` (itself an `Elasticsearch::Error`) and expose `status`, `body` (parsed response), `error_type` and `reason`. Connection failures raise `Elasticsearch::ConnectionError`, and timeouts raise `Elasticsearch::ConnectionTimeout`. A response larger than [`:max_response_size`](#connection-settings) raises `Elasticsearch::ResponseTooLargeError`.

```crystal
begin
  client.get({:index => "test_index", :id => "1"})
rescue e : Elasticsearch::NotFoundError
  puts e.status, e.error_type, e.reason
end

# Suppress errors for given statuses and get the response body back
client.get({:index => "test_index", :id => "1", :ignore => 404})
client.delete({:index => "test_index", :id => "1", :ignore => [404, 409]})
```

`exists`, `indices.exists` and the other `exists*` actions, as well as `ping`, keep returning `true`/`false`.

## Typed responses

Existing methods keep returning `JSON::Any`. For typed access, use the opt-in `*_as` methods, which parse into `Elasticsearch::Types` structs (`JSON::Serializable`). Unknown fields are tolerated, so newer Elasticsearch versions do not break parsing.

```crystal
struct Book
  include JSON::Serializable
  property title : String
end

resp = client.search_as(Book, {:index => "books", :q => "title:crystal"})
resp.hits.total.try &.value
resp.hits.hits.each { |hit| puts hit.source.try &.title }

doc = client.get_as(Book, {:index => "books", :id => "1"})
doc.source.try &.title

multi = client.msearch_as(Book, {:index => "books", :body => [
  {} of String => String, {"query" => {"match" => {"title" => "crystal"}}},
]})
multi.responses.each do |item|
  case item
  when Elasticsearch::Types::MsearchError
    puts item.error.reason
  else
    puts item.hits.hits.size
  end
end
```

Available: `search_as(T, ...)` -> `SearchResponse(T)`, `get_as(T, ...)` -> `GetResponse(T)`, `index_as` -> `IndexResponse`, `count_as` -> `CountResponse`, `bulk_as` -> `BulkResponse`, `update_as(T, ...)` -> `UpdateResponse(T)`, `delete_as` -> `DeleteResponse` (same as `IndexResponse`), `mget_as(T, ...)` -> `MgetResponse(T)` (a failed item has `error` set), `delete_by_query_as` and `update_by_query_as` -> `ByQueryResponse` (only `task` is set with `wait_for_completion=false`), `msearch_as(T, ...)` -> `MsearchResponse(T)` (each item of `responses` is a `SearchResponse(T)` or an `MsearchError`), `scroll_as(T, ...)` -> `SearchResponse(T)` (with `scroll_id`), `field_caps_as` -> `FieldCapsResponse`, `esql.query_as` -> `EsqlResponse` (JSON format only), `search_template_as(T, ...)` -> `SearchResponse(T)`, `msearch_template_as(T, ...)` -> `MsearchResponse(T)`, `reindex_as` -> `ByQueryResponse`, `async_search.submit_as(T, ...)` and `async_search.get_as(T, ...)` -> `AsyncSearchResponse(T)` (results in `response`; `id` is nil when nothing was stored), `async_search.status_as` -> `AsyncSearchStatus`, and the [inference variants](#typed-inference-responses). `aggregations` is a `JSON::Any?`, with [typed access](#typed-aggregations) through `agg` and `agg?`. Error responses raise `ArgumentError` with the Elasticsearch `error.type` and `error.reason`. Limitation: `hits.total` must be the object form, so `rest_total_hits_as_int=true` is not supported by `search_as`, `msearch_as`, `scroll_as` or the template and async search variants.

### Typed aggregations

A `SearchResponse` (from `search_as`, `msearch_as`, `scroll_as` and the others) reads aggregations by name:

```crystal
resp = client.search_as(Book, {:index => "books", :body => {
  "size" => 0,
  "aggs" => {"authors" => {"terms" => {"field" => "author"}, "aggs" => {"pages" => {"avg" => {"field" => "pages"}}}}},
}})
resp.agg("authors").buckets.each do |bucket|
  puts "#{bucket.key.as_s}: #{bucket.doc_count} books, #{bucket.agg("pages").value} pages on average"
end
```

- `agg(name)` returns an `Elasticsearch::Types::Aggregate` and raises `KeyError` when there is no such aggregation; `agg?(name)` returns nil. Both also work on a bucket and on a single-bucket aggregation (`filter`, `nested`, `global`), for sub-aggregations.
- `value : Float64?` is nil for a JSON null (`avg` over no documents), and also when there is no numeric `value`. Also: `value_as_string`, `doc_count : Int64?`.
- `buckets` returns an `Array(Elasticsearch::Types::Bucket)` and raises `KeyError` for an aggregation without buckets. A bucket has `key : JSON::Any` (an object for `composite`), `key_as_string`, `doc_count` and `raw`. In the keyed form (`filters`, `keyed: true`) `key` is the object key, as a string.
- `hits_as(Book)` returns the `HitsMetadata(Book)` of a `top_hits` aggregation.
- `raw` is the `JSON::Any` of the aggregation, for everything else (`stats`, `percentiles` and so on). Names are looked up as returned, so with `typed_keys` include the prefix (`sterms#authors`).

### Typed inference responses

`inference.text_embedding_as`, `sparse_embedding_as`, `rerank_as` and `completion_as` take the same arguments as the untyped methods.

```crystal
resp = client.inference.rerank_as({:inference_id => "my-rerank", :body => {"query" => "crystal", "input" => ["ruby", "crystal"]}})
resp.rerank.each { |doc| puts "#{doc.index}: #{doc.relevance_score} #{doc.text}" }
```

- `TextEmbeddingResponse` sets only one of `text_embedding`, `text_embedding_bytes` and `text_embedding_bits` (`Array(Int8)` vectors for the last two), depending on the endpoint.
- `SparseEmbeddingResponse#sparse_embedding` items have `is_truncated` and `embedding` (token to weight).
- `RerankResponse#rerank` items have `index`, `relevance_score` and an optional `text`.
- `CompletionResponse#completion` items have `result`.

### Async search

The server-side async search API is available under `client.async_search` (`submit`, `get`, `status`, `delete`):

```crystal
res = client.async_search.submit({:index => "test", :body => {"query" => {"match_all" => {} of String => String}}, :wait_for_completion_timeout => "0s", :keep_on_completion => true}).as(JSON::Any)
id = res["id"].as_s
client.async_search.status({:id => id})
client.async_search.get({:id => id})
client.async_search.delete({:id => id})
```


## Connecting to a secured cluster

Since Elasticsearch 8.0 security is enabled by default: a fresh cluster serves HTTPS with a self-signed CA and requires authentication (Elastic Cloud works the same way). Use the following settings:

| Setting     | Description                                                              | Default     |
|-------------|--------------------------------------------------------------------------|-------------|
| `:url`      | Full URL, e.g. `https://user:pass@host:9200` (explicit settings win); may have a [path](#cluster-under-a-path) |             |
| `:scheme`   | `"http"` or `"https"`                                                    | `"http"`    |
| `:host`     | Hostname                                                                 | `"localhost"` |
| `:port`     | Port                                                                     | `9200`      |
| `:user`     | Username for HTTP basic authentication                                   |             |
| `:password` | Password for HTTP basic authentication                                   |             |
| `:ca_file`  | Path to a CA certificate (e.g. `http_ca.crt` of a default ES 8/9 install) |             |
| `:verify`   | Verify the server certificate (`true`/`false`)                           | `true`      |
| `:ca_fingerprint` | SHA-256 fingerprint (hex, colons optional) of a certificate in the server's chain, e.g. the CA printed by the ES setup. Requires `https` | |
| `:allow_insecure_auth` | Allow credentials over plain `http` (development only)         | `false`     |
| `:client_cert` | Path to a PEM client certificate (followed by any intermediates) for mutual TLS |             |
| `:client_key`  | Path to the unencrypted PEM private key of `:client_cert`             |             |
| `:proxy`    | URL of an HTTP proxy, see [HTTP proxy](#http-proxy)                       |             |

Credentials are refused with `http` (they would travel in cleartext) unless `:allow_insecure_auth => true` is set. `:ca_file` is trusted in addition to the system CA store, it does not replace it.

`:ca_fingerprint` pins a certificate instead of trusting a CA file or the system store, so compare the value with the one printed by your own cluster setup. It cannot be combined with `:ca_file` or `:verify => false` (`ArgumentError`). What is checked depends on which certificate is pinned:

* A CA (or intermediate) the server sends with its chain: the server certificate must be issued by it, be within its validity period and match the hostname.
* The server certificate itself: exactly that certificate is accepted. **Its expiry and hostname are not checked.**

A failed check raises `Elasticsearch::ConnectionError` with a message that names `:ca_fingerprint`.

```crystal
require "elasticsearch-crystal/elasticsearch/api"

# Trust the cluster CA (recommended)
client = Elasticsearch::API::Client.new({
  :scheme   => "https",
  :host     => "localhost",
  :port     => 9200,
  :user     => "elastic",
  :password => ENV["ELASTIC_PASSWORD"],
  :ca_file  => "/path/to/http_ca.crt",
})

# Or use a URL
client = Elasticsearch::API::Client.new({:url => "https://elastic:#{ENV["ELASTIC_PASSWORD"]}@localhost:9200", :ca_file => "/path/to/http_ca.crt"})

# Pin the cluster certificate fingerprint instead of a CA file (no CA file needed)
client = Elasticsearch::API::Client.new({
  :scheme          => "https",
  :host            => "localhost",
  :port            => 9200,
  :user            => "elastic",
  :password        => ENV["ELASTIC_PASSWORD"],
  :ca_fingerprint  => "AB:CD:...", # SHA-256 of the CA or server certificate
})

# Development only: skip certificate verification
client = Elasticsearch::API::Client.new({:url => "https://localhost:9200", :user => "elastic", :password => "...", :verify => false})
```

`:client_cert` and `:client_key` authenticate the client with a TLS certificate, e.g. through the Elasticsearch [PKI realm](https://www.elastic.co/docs/deploy-manage/users-roles/cluster-or-deployment-auth/pki), so no user or password is needed. Set both and use `https`. A missing half, plain `http` or a file that cannot be loaded raises `ArgumentError` when the client is built. The key must not be passphrase-protected (OpenSSL would prompt for the passphrase on the terminal).

```crystal
client = Elasticsearch::API::Client.new({
  :scheme      => "https",
  :host        => "localhost",
  :ca_file     => "/path/to/http_ca.crt",
  :client_cert => "/path/to/client.crt",
  :client_key  => "/path/to/client.key",
})
```

Passwords are never included in `inspect`/`to_s` output of the client or in exceptions raised by it. Note that a password embedded in `:url` must be URL-encoded.

Supported with Elasticsearch 7.x (secured), 8.x and 9.x.

## Connecting to Elastic Cloud Serverless

Use your project's Elasticsearch endpoint URL and an [API key](#authentication), and set `:server_mode => :serverless`. Include port `443` in the URL: without a port the client uses `9200`.

```crystal
client = Elasticsearch::API::Client.new({
  :url         => ENV["ELASTICSEARCH_URL"], # e.g. https://my-project.es.us-east-1.aws.elastic.cloud:443
  :api_key     => ENV["ELASTIC_API_KEY"],
  :server_mode => :serverless,
})
```

In serverless mode every request carries `elastic-api-version: 2023-10-31` and uses plain `application/json` / `application/x-ndjson` media types (`:compatibility_version` is not applied). Request bodies are gzip compressed unless you set `:compression => false`. The default `:server_mode` is `:stack`. Serverless does not offer every Elasticsearch API.

Cat APIs return parsed JSON (`JSON::Any`), not a text table, in serverless mode unless `:format => "text"` is passed.

## ES|QL

Run synchronous ES|QL queries (`POST /_query`, Elasticsearch 8.11+):

```crystal
response = client.esql.query({:body => {"query" => "FROM idx | STATS c = COUNT(*) BY name"}}).as(JSON::Any)

# Turn `columns` + `values` into one Hash per row, keyed by column name
result = Elasticsearch::Helpers::ESQL.to_records(response)
result[:columns].map { |column| column["name"].as_s } # => ["c", "name"]
result[:records].first["name"].as_s

# Or run the query and convert it in one call
result = client.esql.query_records({:body => {"query" => "FROM idx | KEEP a, b"}})

# A columnar response does not identify itself, so say so (query_records reads it from the body)
response = client.esql.query({:body => {"query" => "FROM idx | KEEP a, b", "columnar" => true}})
result = Elasticsearch::Helpers::ESQL.to_records(response, columnar: true)

# Other formats (csv, tsv, txt) are returned as a raw String
csv = client.esql.query({:format => "csv", :delimiter => ";", :body => {"query" => "FROM idx | LIMIT 10"}}).as(String)
```

To get your own types instead of hashes, pass a `JSON::Serializable` type:

```crystal
struct Host
  include JSON::Serializable

  @[JSON::Field(key: "host.name")] # dotted column names are plain keys
  getter name : String
  getter requests : Int64?
end

# Run the query and map each row (a "columnar" => true body is handled)
hosts = client.esql.query_records_as(Host, {:body => {"query" => "FROM logs | STATS requests = COUNT(*) BY host.name"}})

# Or map a response you already have (add columnar: true for a columnar one)
hosts = Elasticsearch::Helpers::ESQL.to_records_as(Host, response)
```

A nilable property accepts a null or missing column, and extra columns are ignored. A multi-valued field comes back as an array. A row that does not fit the type raises `Elasticsearch::Helpers::ESQL::RowError` (an `ArgumentError`) with the zero-based row index and the cause. The notes below on partial, columnar and async results apply to these methods too.

URL parameters: `format`, `delimiter`, `drop_null_columns`, `allow_partial_results`. Body fields: `query`, `params`, `filter`, `columnar`, `locale`, `include_ccs_metadata`. The `arrow` format is not supported, and `to_records` needs a JSON response (it raises `ArgumentError` for csv/tsv/txt). With `drop_null_columns`, records hold only the columns listed in `columns`. `client.esql.to_hashes` returns just the rows of a non-`columnar` response.

Things to watch for with `to_records` and `query_records`:

- Partial results: neither returns `is_partial`, and the server allows partial results by default. To detect them, call `query`, check `is_partial`, then call `to_records`; or pass `:allow_partial_results => false` (8.19 / 9.x).
- Columnar responses: without `columnar: true`, `to_records` raises `ArgumentError` only when the row and column counts differ. When they are equal, the data is silently transposed.
- Async queries: check that `is_running` is `false` first. A still-running result can have empty `columns` and `values`, which gives zero records.

For long-running queries use async ES|QL (8.13+; `async_query_stop` needs 8.18+):

```crystal
started = client.esql.async_query({:wait_for_completion_timeout => "1s", :keep_on_completion => true, :body => {"query" => "FROM idx | LIMIT 10"}}).as(JSON::Any)
id = started["id"].as_s

result = client.esql.async_query_get({:id => id, :wait_for_completion_timeout => "30s"}).as(JSON::Any)
result = client.esql.async_query_stop({:id => id}).as(JSON::Any) if result["is_running"].as_bool
client.esql.async_query_delete({:id => id})
```

`Elasticsearch::Helpers::ESQL.async_query` does this for you: it takes the client and the arguments of `async_query`, waits until the query has finished and returns the final JSON response:

```crystal
response = Elasticsearch::Helpers::ESQL.async_query(client,
  {:body => {"query" => "FROM idx | STATS c = COUNT(*)"}}, timeout: 5.minutes)
result = Elasticsearch::Helpers::ESQL.to_records(response)
```

Polls wait on the server (`poll_wait:`, default 10s; keep it below the client's `:request_timeout`, if set). After the optional `timeout`, `AsyncQueryTimeoutError` is raised; its `id` is the query id. The timeout is checked between requests. The stored query is deleted on success, timeout and error, unless `keep_on_completion` was requested. Only the JSON format is supported.

### Query builder

`Elasticsearch::ESQL` builds a query one command at a time. Each command returns a new query, so a base query can be reused:

```crystal
base = Elasticsearch::ESQL.from("employees").where("still_hired == true")
query = base.where("salary > ?").sort("emp_no").keep("first_name", "last_name").limit(3)

puts query
# FROM employees
# | WHERE still_hired == true
# | WHERE salary > ?
# | SORT emp_no
# | KEEP first_name, last_name
# | LIMIT 3

client.esql.query({:query => query, :body => {"params" => [50_000]}}) # also works with async_query
```

Sources are `from` and `ts` (with `metadata:`), `row` and `show`; processing commands are `where`, `eval`, `stats` (with `by:`), `sort`, `keep`, `drop`, `rename`, `limit` (with `by:`), `dedup`, `enrich` (with `on:` and `with:`), `dissect`, `grok`, `mv_expand`, `lookup_join` (with `on:`), `inline_stats` (like `stats`, but it needs at least one aggregation), `change_point` (with `on:`, `as:` and `by:`), `sample`, `metrics_info`, `ts_info`, `uri_parts`, `registered_domain` and `user_agent` (with `regex_file:`, `extract_device_type:` and `properties:`), `ip_location` (with `database_file:`, `properties:` and `first_only:`), and `fork`, `fuse`, `rerank`, `completion` and `mmr` (below). `LOOKUP JOIN` needs 8.18+ or 9.x. Minimum versions of the others: `sample` and `change_point` 8.19 (experimental) or 9.1+ (`change_point` also needs a platinum or trial license, and its `by:` 9.5+), `ts` and `inline_stats` 9.2+, `metrics_info`, `ts_info`, `uri_parts`, `registered_domain` and `user_agent` 9.4+ (the last three in preview), `limit` with `by:` 9.4+ (preview before 9.6), `ip_location` 9.5+ and `dedup` 9.6+ (both in preview).

```crystal
Elasticsearch::ESQL.from("logs-*").stats(total: "COUNT(*)", by: "host.name").sort("total DESC")
Elasticsearch::ESQL.row(message: "a \"quoted\" value").dissect("message", "%{first} %{rest}")
Elasticsearch::ESQL.ts("metrics-*").stats("SUM(RATE(requests))", by: "TBUCKET(1 hour)")
Elasticsearch::ESQL.from("web-logs").user_agent("ua", "agent", properties: ["name", "os"]).sample(0.1)
```

**Escaping and user input.** Column names are backticked when needed, the values of `row`, `dissect`, `grok`, `rerank`, `set`, `WITH` maps and the `user_agent` and `ip_location` options are quoted and escaped, and index and policy names are quoted or validated. The expression strings of `where`, `eval`, `stats`, `inline_stats`, `by:`, the `completion` prompt, a String `query_vector:` and the input of `uri_parts`, `registered_domain`, `user_agent` and `ip_location` are inserted **as they are**: never interpolate user input into them. Pass values with `?` placeholders and `params`. `sort` takes column names (with `ASC`/`DESC` and `NULLS FIRST`/`LAST`), not expressions, and `*` in `keep` and `drop` is a wildcard. `Elasticsearch::ESQL.identifier` and `.literal` escape a name or value for use in your own expression.

Note that `row(a: str)` quotes a String, while `eval(a: str)` inserts it as an expression. To group by a column the user chose, pass `by: Elasticsearch::ESQL.identifier(name)`. `metadata:` names are checked and must look like `_id`.

#### Hybrid search and AI commands

`ESQL.branch` starts a branch of processing commands for `fork`, and `fuse` merges the branches' rows and scores them again. `FUSE` needs a paid or trial license; on a basic license the query raises `Elasticsearch::ApiError`:

```crystal
esql = Elasticsearch::ESQL
F = Elasticsearch::ESQL::Functions

query = esql.from("books", metadata: ["_id", "_index", "_score"])
  .fork(
    esql.branch.where(F.match("title", user_input)).sort("_score DESC").limit(50),
    esql.branch.where(F.match("semantic_title", user_input)).sort("_score DESC").limit(50))
  .fuse # or .fuse(:linear, with: {normalizer: "minmax"})
  .sort("_score DESC")
  .limit(10)

query.rerank(user_input, on: "title", inference_id: "my-reranker")
query.eval(prompt: %(CONCAT("Summarize: ", title))).completion("prompt", inference_id: "my-llm", column: "summary")
query.mmr("title_vector", limit: 3, lambda: 0.5)
```

| Method | Elasticsearch |
| --- | --- |
| `fork` | 9.1+ (preview before 9.4) |
| `fuse` | 9.2+ (preview before 9.5) |
| `rerank` (needs a `rerank` inference endpoint) | 9.2+ (preview before 9.4); `timeout:` 9.5+ |
| `completion` (needs a `completion` inference endpoint) | 9.2+ (preview before 9.3); `timeout:` 9.5+ |
| `mmr` | 9.4+ (preview) |

#### Highlighting and embeddings

`highlight` adds highlighted fragments as `highlight_<field>` columns (9.6+), and `dense_vector` embeds text or image columns with an inference endpoint (9.6+, preview):

```crystal
books = Elasticsearch::ESQL.from("books")
F = Elasticsearch::ESQL::Functions

books.highlight(user_input, on: "title") # or a list, or "*"
books.highlight(F.expression(F.match("title", user_input)), on: "title", prefix: "hl_", with: {number_of_fragments: 0})
books.where(F.match("title", user_input)).highlight # reuses the WHERE condition

books.dense_vector("title", "body")                # title_dense_vector, body_dense_vector
books.dense_vector("title", as: "title_vector", inference_id: "my-embeddings")
books.dense_vector("title", "body", suffix: "_dv") # title_dv, body_dv
```

A String query of `highlight` is quoted (as query string syntax), even if it looks like a function call; only an `ESQL::Functions::Expression` is inserted as it is. `dense_vector` also takes `type:` (`text` or `image`) and `timeout:`.

#### PromQL

`ESQL.promql` starts a query with a PromQL expression on time series indices (Elasticsearch 9.4+ preview, 9.5+ GA; not in 8.19). The other commands can follow it:

```crystal
Elasticsearch::ESQL.promql("sum by (host) (rate(requests))", name: "rps",
  index: "metrics-*", start: Time.utc - 1.hour, end: Time.utc, step: "5m")
  .sort("rps DESC")

# An instant query (9.5+)
Elasticsearch::ESQL.promql("sum(requests)", time: Time.utc)

# One row per series, with multi-valued value and step columns (9.5+ preview)
Elasticsearch::ESQL.promql("rate(requests)", step: "5m").ts_collapse
```

Options are `name:` (the value column), `index:` (one or several), `step:`, `buckets:`, `start:`, `end:`, `time:` and `scrape_interval:`. Times are a `Time`, a String or a Unix timestamp; durations are PromQL durations such as `5m`, or whole seconds. `start:` and `end:` go together, `step:` excludes `buckets:`, and `time:` excludes all four (`ArgumentError`). The expression is inserted **as it is**: never interpolate user input into it.

#### Query settings

`set` adds `SET` directives, which are rendered before the source command (9.3+ preview, 9.4+ GA; individual settings have their own minimum version):

```crystal
Elasticsearch::ESQL.from("logs").set(time_zone: "+05:00").limit(10)
# SET time_zone = "+05:00";
# FROM logs
# | LIMIT 10
```

#### Functions

`Elasticsearch::ESQL::Functions` returns common functions as expression strings, with field names backticked when needed and values quoted and escaped, so user input can be passed as a value:

```crystal
F = Elasticsearch::ESQL::Functions

Elasticsearch::ESQL.from("books")
  .where(F.match("title", user_input, {fuzziness: "AUTO"}))
  .stats(total: F.count, price: F.avg("price"), by: Elasticsearch::ESQL.identifier("author"))
```

| Methods | Elasticsearch |
| --- | --- |
| `count`, `count_distinct`, `sum`, `avg`, `min`, `max`, `median`, `percentile` | 8.11+ |
| `date_trunc`, `date_extract`, `date_format`, `date_parse`, `now` | 8.11+ |
| `coalesce`, `greatest`, `least` | 8.11+ |
| `to_string`, `to_integer`, `to_long`, `to_double`, `to_boolean`, `to_datetime`, `to_ip` | 8.11+ |
| `date_diff` | 8.13+ |
| `concat`, `substring`, `left`, `right`, `length`, `trim`, `ltrim`, `rtrim`, `replace`, `split`, `starts_with`, `ends_with` | 8.11+ |
| `to_lower`, `to_upper` | 8.13+ |
| `locate` | 8.14+ |
| `repeat` | 8.15+ |
| `reverse` | 8.16+ |
| `contains` | 9.2+ |
| `bucket` | 8.14+ |
| `rate`, `irate`, `increase`, `delta`, `idelta` | 9.2+ (preview before 9.4) |
| `avg_over_time`, `min_over_time`, `max_over_time`, `sum_over_time`, `count_over_time`, `count_distinct_over_time`, `first_over_time`, `last_over_time`, `present_over_time`, `absent_over_time` | 9.2+ (preview before 9.4) |
| `deriv`, `percentile_over_time`, `stddev_over_time`, `variance_over_time` | 9.3+ (preview before 9.4) |
| `tbucket` | 9.2+; with a bucket count 9.4+ |
| `trange` | 9.3+ |
| `top`, `weighted_avg` | 8.15+ |
| `mv_avg`, `mv_concat`, `mv_count`, `mv_dedupe`, `mv_max`, `mv_median`, `mv_min`, `mv_sum` | 8.11+ |
| `mv_first`, `mv_last` | 8.13+ |
| `mv_slice`, `mv_sort`, `mv_zip` | 8.14+ |
| `mv_append` | 8.15+ |
| `mv_median_absolute_deviation`, `mv_percentile` | 8.16+ |
| `mv_contains` | 9.2+ (preview) |
| `mv_intersection` | 9.3+ (preview) |
| `mv_intersects`, `mv_union`, `mv_difference` | 9.4+ (preview) |
| `std_dev` | 8.18+ or 9.0+ |
| `categorize` (platinum or trial license) | 8.18+ or 9.0+ (preview in 8.18 and 9.0) |
| `values` | 8.14+ (preview before 9.4) |
| `match`, `qstr` | 8.17+ or 9.0+ (preview before 9.1) |
| `kql` | 8.18+ or 9.0+ (preview before 9.1) |
| `match_phrase` | 8.19+ or 9.1+ |
| `multi_match` | 9.1 to 9.3 only (preview, removed in 9.4) |
| `knn` | 9.2+ (preview before 9.4) |
| `score` | 9.3+ (preview) |

A String in a field or date argument is a column name; use `F.literal(value)` for a value and `F.expression(text)` to nest a function. `coalesce`, `concat`, `greatest` and `least` take no bare String, so each one is `F.field(name)` or `F.literal(value)`. Search text, delimiters and patterns, such as the prefix of `starts_with` or the regex of `replace`, are values: a String there is quoted. Time spans such as `"1 month"` are validated:

```crystal
Elasticsearch::ESQL.from("staff")
  .eval(label: F.coalesce(F.field("nickname"), F.literal("none")))
  .stats(total: F.count, by: F.date_trunc("1 month", "hired"))
```

The time series aggregations (`rate` to `absent_over_time` above) go in the `stats` of an `ESQL.ts` query. Wrap one in `F.expression` to aggregate it across series. Except `count_distinct_over_time` and `percentile_over_time`, they take an optional window, a time span like the size of `tbucket` (before 9.4, a multiple of it):

```crystal
Elasticsearch::ESQL.ts("metrics")
  .where(F.trange("1 day"))
  .stats(total: F.sum(F.expression(F.rate("requests", "10 minutes"))), by: F.tbucket("1 hour"))
```

Options are a Hash or NamedTuple (`match` 8.18+, `qstr` 8.19+, `kql` 9.3+). `qstr` and `kql` take a query in their own syntax: quoting keeps it inside the string, but its operators still apply, so prefer `match` for user input. `score` inserts its expression as it is. There is no `term`: no released Elasticsearch has `TERM`.

### Views and running queries

Views need Elasticsearch 9.4+:

```crystal
client.esql.put_view({:name => "errors", :body => {"query" => "FROM logs | WHERE level == \"error\""}})
client.esql.query({:body => {"query" => "FROM errors | LIMIT 10"}})
client.esql.get_view({:name => "errors"}) # without :name, returns all views
client.esql.delete_view({:name => "errors"})
```

The view `description` body field needs 9.6+, and `put_view`'s `validate` parameter needs 9.7+.

`client.esql.list_queries` returns the running queries under `queries`, keyed by id, and `client.esql.get_query({:id => id})` returns one of them (Elasticsearch 9.1+, experimental).

### Datasets and data sources

These APIs are **experimental** and need Elasticsearch 9.5+. A data source holds the connection to external storage (currently `s3`), and a dataset names data in it that ES|QL can query:

```crystal
client.esql.put_data_source({:name => "s3_logs", :body => {"type" => "s3", "settings" => {"region" => "us-east-1", "auth" => "anonymous"}}})
client.esql.put_dataset({:name => "access_logs", :body => {"data_source" => "s3_logs", "resource" => "s3://logs-bucket/access/**/*.parquet"}})
client.esql.get_dataset({:name => "access_logs"}) # without :name, returns all datasets
client.esql.get_data_source                       # likewise

# A data source cannot be deleted while a dataset uses it
client.esql.delete_dataset({:name => "access_logs"})
client.esql.delete_data_source({:name => "s3_logs"})
```

## Observability

Requests are logged to the `elasticsearch` source of Crystal's `Log`:

```crystal
require "log"

Log.setup("elasticsearch", :debug) # GET /test_index/_search 200 3.2ms
# Log.setup("elasticsearch", :trace) also logs request and response bodies
```

Query strings and headers (including `Authorization`) are never logged. At `trace`, bodies are
logged as sent and received, so they can contain your documents; bodies of the `_security`,
`_inference`, `_snapshot`, `_reindex`, `_watcher`, `_connector` and `_logstash` APIs, ES|QL
data sources and `reload_secure_settings` are redacted, and a body that is not valid UTF-8 is logged as
`[N bytes]`. Bodies of successful streamed responses are not logged.

For tracing or metrics, pass an `Elasticsearch::Instrumentation`. Both hooks receive the same
`Elasticsearch::RequestEvent` (`endpoint_name`, `method`, `path`, `status`, `duration`, `error`, `host`, `port`, `retries`,
`cluster_name`, `node_name`),
so an OpenTelemetry span can be opened in one and closed in the other:

```crystal
class RequestMetrics < Elasticsearch::Instrumentation
  def after_request(event : Elasticsearch::RequestEvent) : Nil
    puts "#{event.endpoint_name} #{event.status} #{event.duration}"
  end
end

client = Elasticsearch::API::Client.new({:instrumentation => RequestMetrics.new})
client.indices.exists({:index => "test_index"}) # indices.exists 200 00:00:00.003...
```

`RequestEvent` has no slot for your own data. To carry a value such as a span from
`before_request` to `after_request`, keep it in the hook, keyed by the event, behind a `Mutex`
because requests run in concurrent fibers:

```crystal
class RequestTimer < Elasticsearch::Instrumentation
  @started = {} of Elasticsearch::RequestEvent => Time
  @lock = Mutex.new

  def before_request(event : Elasticsearch::RequestEvent) : Nil
    @lock.synchronize { @started[event] = Time.utc }
  end

  def after_request(event : Elasticsearch::RequestEvent) : Nil
    if started = @lock.synchronize { @started.delete(event) }
      puts "#{event.endpoint_name} started at #{started}"
    end
  end
end
```

`endpoint_name` is the API name from the Elasticsearch specification. One event covers a request
including its connection retry, and for the block form of `perform_request` it includes the time
spent in the block.

In `after_request`, `host` and `port` name the node of the last attempt (both nil in
`before_request`), e.g. for the OpenTelemetry attributes `server.address` and `server.port`.
`retries` is the number of retries counted in `:max_retries`, 0 when the first attempt is final.
Resending on a new socket after a broken pooled connection is not counted.

`cluster_name` and `node_name` name the cluster and node that answered, which `host` and `port`
do not tell behind a load balancer or proxy. They are read from the headers of the final
response, so no request is added, and are nil when the response does not name them or none was
received. Elastic Cloud names both. A self-managed cluster names only the cluster, from
Elasticsearch 9.6 with `http.headers.cluster_name.enabled: true` (off by default). Use
`cluster_name` for the OpenTelemetry attribute `db.namespace`.

## Custom headers and X-Opaque-Id

Every request sends `Content-Type: application/json`, `User-Agent: elasticsearch-crystal/<VERSION> (Crystal <Crystal::VERSION>)` and `x-elastic-client-meta: es=<VERSION>,cr=<Crystal::VERSION>,t=<VERSION>`.

```crystal
client = Elasticsearch::API::Client.new({
  :host             => "localhost",
  :port             => 9200,
  :headers          => {"X-Team" => "search"},  # default headers for every request
  :opaque_id_prefix => "myapp-",                # prepended to every X-Opaque-Id
  :enable_meta_header => false,                 # optional: drop x-elastic-client-meta
})

# X-Opaque-Id per request (sent as a header, never in the query string)
client.get({:index => "idx", :id => "1", :opaque_id => "job-42"})

# Per-request headers go through the transport (precedence: defaults < client :headers < per-request headers)
client.perform_request("GET", "idx/_search", {} of String => String, nil, {"X-Trace" => "abc"}, "job-42")
```

Any header can be overridden (e.g. `User-Agent`). Header names and values containing CR or LF raise `ArgumentError`, and so does an `Authorization` header over plain `http` unless `:allow_insecure_auth => true` is set. A per-request `Authorization` header also raises `ArgumentError` when the client has credentials (`:api_key`, `:bearer_token`, `:user` or `:token_provider`); to send it instead of them, use `with_options(headers: ...)` (not available with `:token_provider`) or a client without credentials. `X-Opaque-Id` shows up in tasks and slow logs on Elasticsearch 7.x, 8.x and 9.x.

## Upgrading to 9.x

Indices and data streams created in 7.x must be migrated before moving to Elasticsearch 9.x. The following migrate-reindex helpers (Elasticsearch 8.18+ / 9.x) are available on `client.indices`:

- `migrate_reindex` - `POST /_migration/reindex`
- `get_migrate_reindex_status` - `GET /_migration/reindex/{index}/_status`
- `cancel_migrate_reindex` - `POST /_migration/reindex/{index}/_cancel`
- `create_from` - `PUT /_create_from/{source}/{dest}`

`migrate_reindex` currently supports only data streams and only `mode: upgrade`. Its body is the spec object itself:

```crystal
client.indices.migrate_reindex({:body => {"source" => {"index" => "my-data-stream"}, "mode" => "upgrade"}})
```


## Transport

`perform_request` reads the whole response body before returning. Give it a block to stream the body instead, for large exports and streaming endpoints:

```crystal
File.open("export.json", "w") do |file|
  client.perform_request("GET", "my-index/_search", {"size" => "10000"}) do |response|
    IO.copy(response.body_io, file)
  end
end
```

- The block receives an `HTTP::Client::Response` whose `body_io` has not been read; `body_io` is only valid inside the block. The method returns the block's value.
- A 4xx/5xx status raises the same typed error as without a block, and the block is not called. A status listed in `:ignore` does not call it either, and the method returns `nil`.
- Headers, authentication, `:opaque_id`, `:request_timeout` and the product check apply as usual. `:request_timeout` limits each read, not the whole stream.
- A failure while reading `body_io` raises `Elasticsearch::ConnectionError` or `Elasticsearch::ConnectionTimeout`.
- Responses without a body (`HEAD`, `204`) have no `body_io`, so it raises `NilAssertionError`. Use `response.body_io?` for requests that may get one.
- The connection is held until the block ends. It is reused only if the body was read to the end (for chunked responses, until a read returns nothing, as with `gets_to_end`, `IO.copy` or a `while line = response.body_io.gets` loop); otherwise it is closed. A request made inside the block needs a second connection, so it blocks forever with `:pool_size => 1`.

## Connection settings

The client keeps persistent (keep-alive) connections in a small pool that is safe to use from multiple fibers.

```
client = Elasticsearch::API::Client.new({
  :host            => "localhost",
  :port            => 9200,
  :pool_size       => 10,    # max concurrent connections (default 10)
  :connect_timeout => 5,     # seconds, no default (OS behaviour)
  :request_timeout => "30.5", # seconds, applies to read and write, no default
  :max_idle_time   => 50,    # seconds an idle connection is still reused (default 50)
  :max_response_size => 536_870_912, # bytes, default 512 MiB; nil for no limit
  :max_path_length => 4000, # bytes of path and query string, no default (no check)
})
```

- Timeouts are given in seconds; use an `Int32` or a numeric `String` such as `"0.5"` for fractions.
- A timeout raises `Elasticsearch::ConnectionTimeout`. It is not retried unless `:retry_on_timeout` is set, see [Retries](#retries).
- Override the request timeout per call; it is not sent to Elasticsearch: `client.search({:index => "logs", :request_timeout => 30})`. When no client-wide `:request_timeout` is set, such a call discards its connection afterwards, so always passing the override costs connection reuse.
- A pooled connection that has been idle for longer than `:max_idle_time` seconds (default 50) is closed, and the request goes out on a new one, whatever its method. Servers and load balancers close idle connections, often after 60 seconds, and a POST sent on such a connection fails without being resent. Keep the value below the shortest idle timeout between the client and Elasticsearch; `0` disables the check. A negative or non-numeric value raises `ArgumentError` when the client is built.
- A response body larger than `:max_response_size` bytes raises `Elasticsearch::ResponseTooLargeError`. The size is counted after decompression, as the body is read, and error responses count too. The request is not retried and the connection is closed. Raise the limit for larger responses, or pass a block to `perform_request`: what the block reads from `body_io` is not limited. For the streaming inference APIs the limit applies to each event. `nil` (or `0`) disables it; other values that are not a whole number of bytes up to 2147483647 raise `ArgumentError`.
- With `:max_path_length`, a request whose target (the path, including any path of `:url`, plus `?` and the query string, percent-encoded as sent) is longer than this many bytes raises `ArgumentError` and is not sent. Elasticsearch rejects a request line longer than `http.max_initial_line_length` (4 KB by default), which also counts the method and HTTP version, and proxies have limits of their own, so set it somewhat below the smallest one. Long index lists and scroll ids in the path are the usual causes. It takes a positive whole number of bytes up to 2147483647; `nil` (the default) disables the check.
- A reused connection closed by the server is discarded and idempotent requests (GET, HEAD, PUT, DELETE) are resent once on a new connection; this does not count towards `:max_retries`. The new connection is opened for the resend, so other idle connections that went stale do not use it up. POST, and requests sent with `retry: false`, are not resent. On Crystal 1.7 to 1.20, `HTTP::Client` itself may also send a request a second time, see [Retries](#retries).
- `client.close` closes all pooled connections; the client can not be used afterwards.

### Cluster under a path

When a reverse proxy publishes the cluster under a path, include it in `:url`:

```crystal
client = Elasticsearch::API::Client.new({:url => "https://proxy.example.com:443/es"})
client.search # sent to /es/_search
```

- The path is put before every request path, streaming requests included; leading and trailing slashes do not matter. `RequestEvent#path` includes it.
- Percent-encode special characters. A query or fragment in `:url` raises `ArgumentError`.
- Give the port even when it is 443: without one the client uses 9200.
- Percent-encode `@` and `/` in a password (`%40`, `%2F`), and `@` in the path.
- A request path with a `.` or `..` segment, percent-encoded or not, raises `ArgumentError`.
- It cannot be combined with `:cloud_id`.
- It cannot be combined with [sniffing](#sniffing), as the addresses nodes publish carry no path, and `:hosts` entries cannot have one.

### HTTP proxy

Set `:proxy` to send all requests through an HTTP proxy:

```crystal
client = Elasticsearch::API::Client.new({
  :url   => "https://es.example.com:9200",
  :api_key => ENV["ES_API_KEY"],
  :proxy => "http://user:password@proxy.example.com:3128", # credentials are optional
})
```

- With `https` the client opens a `CONNECT` tunnel and does TLS with Elasticsearch inside it, so certificates are verified as without a proxy (`:ca_file`, `:ca_fingerprint`, `:client_cert` and `:verify` apply). With plain `http` the proxy sees the whole request, `Authorization` included.
- The proxy URL must start with `http://` (the port defaults to 80); connecting to the proxy itself over TLS is not supported. Percent-encode special characters in the user and password. They are sent as `Proxy-Authorization: Basic`, unencrypted between the client and the proxy, and are redacted from `inspect` output.
- A refused tunnel or a `407` answer raises `Elasticsearch::ConnectionError`.
- When the proxy is down or refuses a request, the node being tried is marked dead and the request is [retried](#retries) as for any connection error, except after a `407`.
- The `HTTP_PROXY`, `HTTPS_PROXY` and `NO_PROXY` environment variables are not read.

## Multiple nodes

Pass the base URL of each node in `:hosts` instead of `:host`/`:port`, `:url` or `:cloud_id`:

```crystal
client = Elasticsearch::API::Client.new({
  :hosts                    => ["https://es1:9200", "https://es2:9200"],
  :api_key                  => ENV["ES_API_KEY"],
  :dead_node_backoff_factor => 1,  # seconds (default 1)
  :max_dead_node_backoff    => 30, # seconds (default 30)
})
```

- All entries use the same scheme. Credentials and TLS settings apply to every node; userinfo and paths in an entry are rejected.
- Requests rotate round-robin over the live nodes, starting at a random one. `:pool_size` is per node.
- A node that fails with a connection error or a timeout (including a per-request `:request_timeout`) is skipped for `factor * 2 ** (failures - 1)` seconds, at most the maximum, then tried again. A response resets its failure count. An HTTP error status does not mark a node dead.
- When every node is dead, the one due back soonest is used.
- A failed request is retried on the next node, see [Retries](#retries).
- Which nodes are dead is tracked separately by the client, each of its namespaces (`client.indices`, ...) and each `with_options` child, as connection pools are.

## Sniffing

The client can ask the cluster for its nodes (`GET /_nodes/_all/http`) and use those instead of the configured ones. It is off by default.

```crystal
client = Elasticsearch::API::Client.new({
  :hosts                      => ["http://es1:9200"], # seed nodes; :host/:port works too
  :sniff_on_start             => true, # before the first request, which waits for it
  :sniff_on_node_failure      => true, # in the background after a connection error or timeout
  :sniff_interval             => 60,   # seconds, in the background (default: off)
  :sniff_timeout              => 1,    # seconds per node asked (default 1)
  :min_delay_between_sniffing => 10,   # seconds (default 10)
})
```

- **Leave sniffing off behind proxies or load balancers:** the addresses the nodes publish are usually not reachable from the client. With `:cloud_id` or `:server_mode => :serverless` it raises `ArgumentError`.
- **Your credentials are sent to every address the cluster publishes**, so only sniff a cluster you trust. Over plain `http` they travel in cleartext to each of them.
- Sniffed nodes use the same scheme, credentials, headers and TLS settings as the configured ones. A node publishing `hostname/ip:port` is reached by its hostname, so certificates are verified against it. Dedicated master nodes are skipped.
- The user needs the `monitor` cluster privilege. A failed or empty sniff keeps the current nodes; a failure also logs a warning. When no current node answers, the configured (seed) nodes are asked, and a seed that answers stays in use alongside the reported nodes. With `:proxy`, sniffs and sniffed nodes go through it.
- The client, each namespace (`client.indices`, ...) and each `with_options` child sniffs for itself, starting with its first request. `close` stops the interval fiber; close `with_options` children too when `:sniff_interval` is set.
- Fractions of a second are given as a String, such as `"0.5"`.

## Retries

A failed request is retried on the next node, up to 3 times by default and immediately unless a delay is set (see below). With one node, it is retried on that node.

```crystal
client = Elasticsearch::API::Client.new({
  :hosts            => ["http://es1:9200", "http://es2:9200"],
  :max_retries      => 3,                    # default; 0 disables retries
  :retry_on_status  => [429, 502, 503, 504], # default
  :retry_on_timeout => false,                # default
})
```

- GET, HEAD, PUT and DELETE are retried after a connection error or a status in `:retry_on_status`.
- POST is retried only when the connection could not be opened, so the request was never sent. It is not retried on an error status, nor after a connection lost while waiting for the answer. This is stricter than `elastic-transport-python`, which retries every method.
- Timeouts, including connect timeouts, are retried only with `:retry_on_timeout => true`. POST is then retried after a connect timeout, never after a read or write timeout. Each attempt has its own timeouts, so a call can take several times as long.
- **Crystal 1.7 to 1.20:** `HTTP::Client` itself sends a request a second time when the connection fails after it was opened, including on a read timeout, and for POST too (so `bulk` can be applied twice). This is inside one attempt and can add to the number of sends above. Crystal 1.0 to 1.6 and 1.21 or later are kept from doing this.
- A status listed in `:ignore` is not retried. The block form of `perform_request` never retries once it has called the block.
- When the retries run out, the error of the last attempt is raised (`ConnectionError`, `ConnectionTimeout` or an `ApiError` subclass). Logs and `:instrumentation` hooks report one request, with the final outcome.

A request that must not run twice can opt out with `retry: false`. It is then treated like a POST: retried only when it was never sent, and not resent on a stale connection, on any Crystal version. The actions that trigger work with a PUT do this already: `watcher.execute_watch`, `slm.execute_lifecycle`, `enrich.execute_policy` and `security.create_service_token`.

```crystal
client.perform_request("PUT", "_watcher/watch/my_watch/_execute", retry: false)
```
- Invalid values raise `ArgumentError`.

With one node, or when the whole cluster answers 429 or 503, immediate retries are used up within milliseconds. To wait between attempts, set both `:retry_backoff_base` and `:retry_backoff_cap`, in seconds. Both default to 0, and there is no delay unless both are above 0.

```crystal
client = Elasticsearch::API::Client.new({
  :retry_backoff_base => 0.5,
  :retry_backoff_cap  => 8,
})
```

Before retry `n` (1 for the first) the client sleeps a random time between 0 and `min(cap, base * 2 ** (n - 1))` seconds. A negative or non-numeric value, or a cap below the base when both are above 0, raises `ArgumentError` when the client is built. The one-time resend on a stale pooled connection is not delayed, and `Retry-After` headers are not read.

## Compression

Set `:compression => true` (default `false`, `true` with `:server_mode => :serverless`) to gzip request bodies, including bulk and msearch NDJSON, and send them with `Content-Encoding: gzip`. This saves bandwidth on large requests at the cost of some CPU. Any value other than `true`, `false`, `"true"`, `"false"` or `nil` raises `ArgumentError` on the first request.

```crystal
client = Elasticsearch::API::Client.new({:host => "localhost", :port => 9200, :compression => true})
```

- Compressed responses need no setting: Crystal's `HTTP::Client` sends `Accept-Encoding: gzip, deflate` and decompresses the response before the client parses it, with or without `:compression`. Elasticsearch compresses responses when `http.compression` is enabled (the default over plain HTTP; off by default when HTTPS is enabled). Request compression is not affected by that setting.
- If you set an `Accept-Encoding` header yourself, `HTTP::Client` no longer decompresses, and the normal form of `perform_request` raises on a gzip response. Set `Accept-Encoding` only with the streaming (block) form, where the body arrives as sent by the server.
- Empty bodies are not compressed, nor are bodies of requests that already carry a `Content-Encoding` header.
- `:compression_level` sets the gzip level, from `0` (no compression, fastest) to `9` (smallest body), as an Integer or numeric String; when unset, zlib's default level is used. A lower level trades body size for CPU time, e.g. for bulk indexing. It does not turn compression on by itself: set `:compression => true` too, except with `:server_mode => :serverless`, where compression is already on. Other values raise `ArgumentError` when the client is built.

```crystal
client = Elasticsearch::API::Client.new({:host => "localhost", :port => 9200, :compression => true, :compression_level => 1})
```

## Documentation

API reference: https://paktek123.github.io/elasticsearch-crystal/

## Removed APIs

Endpoints that no longer exist in Elasticsearch 8/9 (benchmark, warmers, `optimize`, `get_aliases`, `flush_synced`, `upgrade`, `exists_type`, and others) have been removed. See [CHANGELOG.md](CHANGELOG.md) for the full list and replacements.

## Per-request options

`with_options` returns a lightweight child client that shares the parent's settings and applies the given options to every request, including those made through its namespaces. Child headers are merged over the parent's `:headers`, and the parent is never modified.

```
client = Elasticsearch::API::Client.new({:host => "localhost", :port => 9200})

child = client.with_options(
  headers: {"X-Team" => "search"},
  request_timeout: 5,   # seconds (or a Time::Span); applies to connect and read
  opaque_id: "req-42"   # sent as X-Opaque-Id
)

child.indices.create({:index => "test_index"})
child.with_options(headers: {"X-Team" => "ops"}) # further children merge over this one
client.cat.health                                # unchanged: no extra headers or timeout
```

A child can use other credentials, for example to act for one of several users:

```
client.with_options(api_key: "...")                    # Authorization: ApiKey ...
client.with_options(bearer_token: "...")               # Authorization: Bearer ...
client.with_options(user: "alice", password: "...")    # basic auth
```

Each replaces every client-level credential: `:api_key`, `:api_key_id`, `:bearer_token`, `:token_provider`, `:user`, `:password`, credentials in `:url` and an `Authorization` entry in `:headers`. Passing more than one kind (an `Authorization` entry in `headers:` included), or only one of `user:` and `password:`, raises `ArgumentError`. Over plain `http`, all of these and an `Authorization` entry in `headers:` raise `ArgumentError` unless the client was built with `:allow_insecure_auth => true`. An `Authorization` entry in `headers:` replaces them in the same way, except for a `:token_provider`, with which it raises `ArgumentError`.

A child can also ignore statuses and change the retry settings:

```
child = client.with_options(
  ignore: 404,              # or an Array(Int32); not raised on any request of the child
  max_retries: 0,           # 0 disables retries
  retry_on_status: [429, 503],
  retry_on_timeout: true,
  retry_backoff_base: 0.5,  # seconds
  retry_backoff_cap: 10     # seconds
)

child.indices.delete({:index => "missing"}) # no NotFoundError
child.indices.exists({:index => "missing"}) # => false
```

An `:ignore` argument on a call replaces the child's `ignore`. The retry options are validated like the client settings of the same names (`ArgumentError`). Options left out are inherited from the parent.

### Reindex task management (Elasticsearch 9.5+)

```
# Inspect, list and cancel an asynchronous reindex task
client.get_reindex({:task_id => "node_id:123", :wait_for_completion => "true", :timeout => "30s"})
client.list_reindex({:detailed => "true"})
client.cancel_reindex({:task_id => "node_id:123"})
```

## Thread safety

A single `Elasticsearch::API::Client` may be shared across fibers and threads (including `Fiber::ExecutionContext::Parallel` on Crystal 1.22+). Namespace clients are created in `initialize` and settings are deep-copied on construction (nested hashes such as `:headers` included), so changing your hash afterwards does not affect the client. `client.settings` returns a redacted copy. The connection pool is created on first use under a lock, so parallel first requests share one pool of at most `:pool_size` connections.

## Roadmap

Right now this although covers most of the Elasticsearch API, still lacks certain functionality. The next features will be driven by community demand.
- Make the repo more 'Crystal' Lang style, it follows ruby conventions or no conventions at all right now
- Code is a bit repetitive in places
- Same functionality as the Ruby Elasticsearch Library

## API coverage

See [API_COVERAGE.md](API_COVERAGE.md) for a generated report of implemented, missing and stale endpoints and params versus the official Elasticsearch specification (9.6 branch). Private, feature-flagged and serverless-only endpoints are listed separately rather than counted as missing, missing experimental and deprecated endpoints are marked, and the summary also counts the missing stable ones. Endpoints the specification names differently from the client are listed in `RENAMED` in `scripts/api_coverage_lib.cr`.

## Issues and Bugs

Although there is a test suite of Elasticsearch there are bound to be many bugs. Please raise an issue with steps to reproduce and any stack traces. Contributions are welcome to fix.

## Contribute

Contributions are welcome!

- Run a local Elasticsearch on port 9250: `docker run -d -p 9250:9200 -e discovery.type=single-node -e xpack.security.enabled=false -e path.repo=/tmp docker.elastic.co/elasticsearch/elasticsearch:8.19.27`

  The snapshot specs register `fs` repositories, so the cluster needs `path.repo` set (as above, and in CI).

- Run the offline unit specs (no Elasticsearch needed) with `make unit-test`

- Point the tests at a different cluster with `ES_CRYSTAL_TEST_URL` (default `http://localhost:9250`), e.g. `ES_CRYSTAL_TEST_URL=http://es.internal:9200 make run-test`. Use `http://`: the client does not support https yet. The specs wait for the cluster to reach yellow status before starting, and delete all non-system indices, templates and snapshot repositories after every spec, so **never point it at a cluster holding data you care about**. The wipe refuses to run against a non-local host unless `ES_TEST_ALLOW_REMOTE=1` is set. The cluster must not require authentication.

- Run the test suite interested in `crystal spec test/integration/cat/*` (or everything with `make run-test`)

- Run the TLS, auth and `security` specs against a security-enabled cluster (default port 9200):

  ```
  docker run -d --name es-secured -p 9200:9200 -e ELASTIC_PASSWORD=changeme -e discovery.type=single-node docker.elastic.co/elasticsearch/elasticsearch:8.19.27
  # once the cluster has started
  docker cp es-secured:/usr/share/elasticsearch/config/certs/http_ca.crt .
  ELASTIC_PASSWORD=changeme ES_CA_FILE=$PWD/http_ca.crt make run-secure-test
  ```

  `ES_SECURE_HOST` (default `localhost`) and `ES_SECURE_PORT` (default `9200`) select the cluster. Without `ES_CA_FILE`, certificate verification is skipped for a local host, and the specs are pending for any other host.

- Run the end-to-end specs with `make e2e-test`. `e2e/` is a small application that installs this shard as a dependency and uses it the way a user would. It needs the cluster on port 9250 (or `ES_CRYSTAL_TEST_URL`) and only deletes its own `e2e-` indices.
- Run the API tests shared by the Elasticsearch clients ([elasticsearch-clients-tests](https://github.com/elastic/elasticsearch-clients-tests)) with `make yaml-tests ES_BRANCH=9.6`, using the branch that matches the cluster on port 9250 (e.g. `8.19`). It clones that branch into `tmp/` and, like `make run-test`, deletes data from the cluster. To enable another folder, add it to `ENABLED` in `test/yaml/core_spec.cr` and add any API it calls to the table in `test/yaml/dispatch.cr`; a file that cannot pass yet goes in `SKIP` with its reason and issue number.

- The `security` folder and `ssl.yml` of those tests need the security-enabled cluster above, started with `-e xpack.license.self_generated.type=trial`: run `ELASTIC_PASSWORD=changeme ES_CA_FILE=$PWD/http_ca.crt make yaml-tests-secured ES_BRANCH=8.19`. They are listed in `test/yaml/secured_spec.cr`, create and delete users, roles and API keys, and refuse a non-local host unless `ES_TEST_ALLOW_REMOTE=1` is set. `ssl.yml` passes only when the cluster uses PEM certificates, as set up in the `yaml-tests-secured` CI job; with the PKCS#12 ones of the command above it fails.

- Version-gate a spec with `skip_unless_es(">= 9.0")` at the top of an `it` block (a bare version such as `"9"` means exactly 9.0.0; use an operator for ranges)

- Build the API docs locally with `crystal docs src/elasticsearch/api.cr && open docs/index.html`

- Unit specs (request building, response handling) need no Elasticsearch: `crystal spec test/unit` or `make unit-test`

- Fork the repo and work on your feature in a branch

- Make a PR

### Regenerating the API coverage report

`API_COVERAGE.md` is generated, do not edit it by hand. It needs network access to download `schema.json` from `elastic/elasticsearch-specification`:

```
make api-coverage                          # branch 9.6
make api-coverage ARGS="--branch 8.19"     # another branch (writes API_COVERAGE.md; add --out FILE to write elsewhere)
make unit-test                             # offline unit spec for the diffing logic
```

## Cluster and nodes admin APIs

```crystal
client.cluster.remote_info
client.cluster.info({:target => "http"})
client.cluster.post_voting_config_exclusions({:node_names => "node-1", :timeout => "5s"})
client.cluster.delete_voting_config_exclusions({:wait_for_removal => "false"})
client.nodes.reload_secure_settings
client.nodes.usage({:metric => "rest_actions"})
```
