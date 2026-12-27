# Runs the shared YAML API tests against the integration cluster; see `make yaml-tests`.
# YAML_TESTS_DIR is the `tests` folder of an elasticsearch-clients-tests checkout.
require "../spec_helper"
require "./dispatch"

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
           "text_structure", "transform", "xpack_info.yml",
           "machine_learning"]

# Files that cannot pass yet, by path under `tests/`, each with the reason and issue number.
SKIP = {
  "indices/20_data_lifecycle.yml"                        => "expects a cluster without built-in data streams (9.6), #450",
  "indices/stats.yml"                                    => "expects an index left by other tests, #450",
  "indices/get_field_mapping.yml"                        => "indices.get_field_mapping fails on these arguments, #401",
  "indices/recovery.yml"                                 => "needs an Array :index, #448",
  "indices/resolve_cluster.yml"                          => "needs Array query parameters, #447",
  "license/10_stack.yml"                                 => "the cluster rejects the test license as invalid, #451",
  "machine_learning/model_snapshots.yml"                 => "indices.refresh needs an Array :index, #472",
  "machine_learning/upgrade_job_snapshot.yml"            => "indices.refresh needs an Array :index, #472",
  "ssl.yml"                                              => "the certificates API needs security enabled, #451",
  "search_application/20_behavioral_analytics.yml"       => "deprecated APIs the client does not have, #451",
  "search_application/30_behavioral_analytics_event.yml" => "deprecated APIs the client does not have, #451",
}

root = ENV["YAML_TESTS_DIR"]? || raise "YAML_TESTS_DIR is not set; run `make yaml-tests`"

# Some tests send their own test `Authorization` header, which the client refuses
# over plain http unless told otherwise. Only allowed for a local cluster.
private def yaml_client : Elasticsearch::API::Client
  settings = Elasticsearch::API::Common::Settings.new
  Elasticsearch::Test.settings.each { |key, value| settings[key] = value }
  host = Elasticsearch::Test.url.host || "localhost"
  settings[:allow_insecure_auth] = true if Elasticsearch::Test::LOCAL_HOSTS.includes?(host)
  Elasticsearch::Test::Client.new(settings)
end

describe "elasticsearch-clients-tests" do
  runner = Elasticsearch::YamlRunner::Runner(Elasticsearch::API::Client).new(
    yaml_client, Elasticsearch::YamlRunner::Dispatch::TABLE)

  ENABLED.each do |entry|
    path = File.join(root, entry)
    # Some entries exist on only one branch of the tests.
    next unless File.exists?(path)
    files = File.directory?(path) ? Dir.children(path).select(&.ends_with?(".yml")).sort!.map { |name| "#{entry}/#{name}" } : [entry]

    files.each do |file|
      if reason = SKIP[file]?
        pending "#{file} (#{reason})"
        next
      end

      it file do
        report = runner.run(File.join(root, file))
        report.skipped.try { |why| pending!(why) }
        errors = report.results.compact_map(&.error)
        fail(errors.join("\n")) unless errors.empty?
      end
    end
  end
end
