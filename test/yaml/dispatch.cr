require "../../src/elasticsearch/api"
require "./runner"

module Elasticsearch::YamlRunner
  # The APIs the YAML tests can call, mapped to the client methods.
  module Dispatch
    alias Value = String | Bool | Nil | Array(JSON::Any) | Hash(String, JSON::Any) | Int64 | Float64
    alias Handler = Proc(Elasticsearch::API::Client, Args, JSON::Any)

    # Argument names the tests may use. A method rejects the ones it does not support.
    ARGUMENTS = [:index, :id, :body, :q, :refresh, :ignore, :requests_per_second, :scroll, :task_id,
                 :term_statistics, :wait_for_completion]

    TABLE = {
      "bulk"           => Handler.new { |client, args| response(client.bulk(arguments(args))) },
      "count"          => Handler.new { |client, args| response(client.count(arguments(args))) },
      "delete"         => Handler.new { |client, args| response(client.delete(document(args))) },
      "exists"         => Handler.new { |client, args| JSON::Any.new(client.exists(document(args))) },
      "get"            => Handler.new { |client, args| response(client.get(document(args))) },
      "index"          => Handler.new { |client, args| response(client.index(document(args))) },
      "indices.create" => Handler.new { |client, args| response(client.indices.create(arguments(args))) },
      "indices.delete" => Handler.new { |client, args| response(client.indices.delete(arguments(args))) },
      "info"           => Handler.new { |client, args| response(client.info(arguments(args))) },
      "ping"           => Handler.new { |client, args| JSON::Any.new(client.ping(arguments(args))) },
      "search"         => Handler.new { |client, args| response(client.search(arguments(args))) },
    }.merge(DOCUMENTS)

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

    # Arguments of a document API: the client still wants a `:type` (#164), and
    # `index` reads `:id` even when the server is to generate it.
    private def self.document(args : Args) : Hash(Symbol, Value)
      result = arguments(args)
      result[:type] = "_doc"
      result[:id] = nil unless result.has_key?(:id)
      result
    end

    private def self.response(body : JSON::Any | String) : JSON::Any
      body.is_a?(String) ? JSON::Any.new(body) : body
    end
  end
end

require "./dispatch/documents"
