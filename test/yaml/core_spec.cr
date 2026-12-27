# Runs the shared YAML API tests against the integration cluster; see `make yaml-tests`.
# YAML_TESTS_DIR is the `tests` folder of an elasticsearch-clients-tests checkout.
require "../spec_helper"
require "./dispatch"

# Folders and files under `tests/` that are run. Add new ones here.
ENABLED = ["ping", "info_stack.yml", "index", "get", "get.yml", "exists", "delete", "count", "search",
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
           "indices"]

# Files that cannot pass yet, by path under `tests/`, each with the reason and issue number.
SKIP = {
  "indices/20_data_lifecycle.yml" => "expects a cluster without built-in data streams (9.6), #450",
  "indices/stats.yml"             => "expects an index left by other tests, #450",
  "indices/get_field_mapping.yml" => "indices.get_field_mapping fails on these arguments, #401",
  "indices/recovery.yml"          => "needs an Array :index, #448",
  "indices/resolve_cluster.yml"   => "needs Array query parameters, #447",
}

root = ENV["YAML_TESTS_DIR"]? || raise "YAML_TESTS_DIR is not set; run `make yaml-tests`"

describe "elasticsearch-clients-tests" do
  runner = Elasticsearch::YamlRunner::Runner(Elasticsearch::API::Client).new(
    Elasticsearch::Test.client, Elasticsearch::YamlRunner::Dispatch::TABLE)

  ENABLED.each do |entry|
    path = File.join(root, entry)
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
