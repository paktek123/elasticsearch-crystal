# Runs the shared YAML API tests against the integration cluster; see `make yaml-tests`.
# YAML_TESTS_DIR is the `tests` folder of an elasticsearch-clients-tests checkout.
require "../spec_helper"
require "./examples"

# Folders and files under `tests/` that are run. Add new ones here.
# health_report.yml expects a green cluster, so it runs before anything creates an index.
ENABLED = ["ping", "info_stack.yml",
           "health_report.yml",
           "index", "get", "get.yml", "exists", "delete", "count", "search",
           "bulk", "create", "update", "mget.yml", "get_source", "exists_source", "explain", "termvectors",
           "mtermvectors", "delete_by_query", "update_by_query", "reindex",
           "cat",
           "cluster",
           "nodes",
           "enrich",
           "ilm",
           "ingest",
           "logstash",
           "query_rules",
           "synonyms",
           "tasks.yml",
           "async_search",
           "eql",
           "esql",
           "field_caps",
           "msearch.yml",
           "msearch_template.yml",
           "point_in_time",
           "rank_eval.yml",
           "script",
           "scroll",
           "search_mvt",
           "search_shards.yml",
           "search_template",
           "sql",
           "terms_enum",
           "validate_query",
           "indices",
           "dangling_indices", "features", "graph", "license", "migration",
           "search_application", "searchable_snapshots", "simulate", "snapshot", "ssl.yml", "streams",
           "text_structure", "transform", "xpack_info.yml"]

# Files that cannot pass yet, by path under `tests/`, each with the reason and issue number.
SKIP = {
  "indices/20_data_lifecycle.yml"                        => "expects a cluster without built-in data streams (9.6), #450",
  "indices/stats.yml"                                    => "expects an index left by other tests, #450",
  "indices/get_field_mapping.yml"                        => "indices.get_field_mapping fails on these arguments, #401",
  "indices/recovery.yml"                                 => "needs an Array :index, #448",
  "indices/resolve_cluster.yml"                          => "needs Array query parameters, #447",
  "license/10_stack.yml"                                 => "the cluster rejects the test license as invalid, #451",
  "ssl.yml"                                              => "needs security enabled, so it runs in test/yaml/secured_spec.cr",
  "search_application/20_behavioral_analytics.yml"       => "deprecated APIs the client does not have, #451",
  "search_application/30_behavioral_analytics_event.yml" => "deprecated APIs the client does not have, #451",
}

describe "elasticsearch-clients-tests" do
  Elasticsearch::YamlRunner.define_examples(Elasticsearch::Test.client, ENABLED, SKIP)
end
