require "../../src/elasticsearch/api"
require "./runner"

module Elasticsearch::YamlRunner
  # The APIs the YAML tests can call, mapped to the client methods.
  module Dispatch
    alias Value = String | Bool | Nil | Array(JSON::Any) | Hash(String, JSON::Any) | Int64 | Float64
    alias Handler = Proc(Elasticsearch::API::Client, Args, JSON::Any)

    # Argument names the tests may use. A method rejects the ones it does not support.
    ARGUMENTS = [:index, :id, :body, :q, :refresh, :ignore, :requests_per_second, :scroll, :task_id,
                 :term_statistics, :wait_for_completion, :format, :expand_wildcards, :full_id, :h,
                 :name, :target, :node_id, :node_ids, :max_archive_version, :type, :transform_id,
                 :keep_on_completion, :wait_for_completion_timeout, :fields, :field, :x, :y, :zoom,
                 :routing, :keep_alive, :policy, :rule_id, :ruleset_id, :set_id, :actions, :alias,
                 :block, :target_index, :status, :include_defaults, :flat_settings, :master_timeout,
                 :wait_for_active_shards, :max_num_segments, :run_expensive_tasks, :fielddata,
                 :request, :human, :wait_for_status, :rest_total_hits_as_int, :dest, :source,
                 :repository, :snapshot, :target_snapshot, :storage, :collection_name, :event_type,
                 :documents_to_sample, :timeout, :line_merge_size_limit, :lines_to_sample, :dry_run,
                 :acknowledge,
                 :allow_no_forecasts, :cache_size, :calendar_id, :datafeed_id, :delete_user_annotations,
                 :deployment_id, :enabled, :end, :event_id, :filter_id, :force, :forecast_id, :from,
                 :job_id, :model_alias, :model_id, :part, :priority, :size, :snapshot_id, :start,
                 :wait_for,
                 :connector_id, :connector_sync_job_id, :hard, :watch_id,
                 :application, :ids, :namespace, :service, :uid, :username, :with_profile_uid]

    TABLE = {
      "bulk"           => Handler.new { |client, args| response(client.bulk(arguments(args))) },
      "count"          => Handler.new { |client, args| response(client.count(arguments(args))) },
      "delete"         => Handler.new { |client, args| response(client.delete(arguments(args))) },
      "exists"         => Handler.new { |client, args| JSON::Any.new(client.exists(arguments(args))) },
      "get"            => Handler.new { |client, args| response(client.get(arguments(args))) },
      "index"          => Handler.new { |client, args| response(client.index(arguments(args))) },
      "indices.create" => Handler.new { |client, args| response(client.indices.create(arguments(args))) },
      "indices.delete" => Handler.new { |client, args| response(client.indices.delete(arguments(args))) },
      "info"           => Handler.new { |client, args| response(client.info(arguments(args))) },
      "ping"           => Handler.new { |client, args| JSON::Any.new(client.ping(arguments(args))) },
      "search"         => Handler.new { |client, args| response(client.search(arguments(args))) },
    }.merge(DOCUMENTS).merge(CLUSTER).merge(MANAGEMENT).merge(SEARCH).merge(INDICES).merge(PLATFORM).merge(CONNECTORS).merge(MACHINE_LEARNING).merge(SECURITY)

    # The YAML arguments as client arguments. Raises on a name not in `ARGUMENTS`,
    # so that nothing a test asks for is silently dropped.
    def self.arguments(args : Args) : Hash(Symbol, Value)
      result = {} of Symbol => Value
      args.each do |name, value|
        key = ARGUMENTS.find { |symbol| symbol.to_s == name } ||
              raise Failure.new("unsupported argument #{name.inspect}")
        raw = value.raw
        result[key] = case raw
                      when Array then value.as_a
                      when Hash  then value.as_h
                      else            raw.as(Value)
                      end
      end
      # The tests write some ids as numbers; the client wants a String.
      if (id = result[:id]?).is_a?(Int64)
        result[:id] = id.to_s
      end
      result
    end

    private def self.response(body : JSON::Any | String) : JSON::Any
      body.is_a?(String) ? JSON::Any.new(body) : body
    end
  end
end

require "./dispatch/documents"
require "./dispatch/cluster"
require "./dispatch/management"
require "./dispatch/search"
require "./dispatch/indices"
require "./dispatch/platform"
require "./dispatch/machine_learning"
require "./dispatch/connectors"
require "./dispatch/security"
