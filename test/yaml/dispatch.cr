require "../../src/elasticsearch/api"
require "./runner"

module Elasticsearch::YamlRunner
  # The APIs the YAML tests can call, mapped to the client methods.
  module Dispatch
    alias Value = String | Bool | Nil | Array(JSON::Any) | Hash(String, JSON::Any) | Int64 | Float64
    alias Handler = Proc(Elasticsearch::API::Client, Args, JSON::Any)

    # Argument names the tests may use. A method rejects the ones it does not support.
    ARGUMENTS = [:index, :id, :body, :q, :refresh, :ignore, :requests_per_second, :scroll, :task_id,
                 :term_statistics, :wait_for_completion, :keep_on_completion,
                 :wait_for_completion_timeout, :name, :fields, :field, :x, :y, :zoom, :routing,
                 :keep_alive, :format,
                 :dest, :source, :repository, :snapshot, :target_snapshot, :storage,
                 :collection_name, :event_type, :documents_to_sample, :timeout,
                 :line_merge_size_limit, :lines_to_sample, :transform_id, :dry_run, :acknowledge]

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
    }.merge(DOCUMENTS).merge(SEARCH).merge(PLATFORM)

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
require "./dispatch/search"
require "./dispatch/platform"
