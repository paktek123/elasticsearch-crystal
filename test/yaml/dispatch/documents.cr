# The document APIs of the dispatch table.
module Elasticsearch::YamlRunner
  module Dispatch
    DOCUMENTS = {
      "create"                     => Handler.new { |client, args| response(client.create(create_arguments(args))) },
      "delete_by_query"            => Handler.new { |client, args| response(client.delete_by_query(arguments(args))) },
      "delete_by_query_rethrottle" => Handler.new { |client, args| response(client.delete_by_query_rethrottle(arguments(args))) },
      "exists_source"              => Handler.new { |client, args| JSON::Any.new(client.exists_source(arguments(args))) },
      "explain"                    => Handler.new { |client, args| response(client.explain(arguments(args))) },
      "get_source"                 => Handler.new { |client, args| response(client.get_source(arguments(args))) },
      "indices.refresh"            => Handler.new { |client, args| response(client.indices.refresh(refresh_arguments(args))) },
      "mget"                       => Handler.new { |client, args| response(client.mget(arguments(args))) },
      "mtermvectors"               => Handler.new { |client, args| response(client.mtermvectors(arguments(args))) },
      "reindex"                    => Handler.new { |client, args| response(client.reindex(arguments(args))) },
      "reindex_rethrottle"         => Handler.new { |client, args| response(client.reindex_rethrottle(arguments(args))) },
      "termvectors"                => Handler.new { |client, args| response(client.termvectors(arguments(args))) },
      "update"                     => Handler.new { |client, args| response(client.update(arguments(args))) },
      "update_by_query"            => Handler.new { |client, args| response(client.update_by_query(arguments(args))) },
    }

    # `create` still wants a `:type` (#374).
    private def self.create_arguments(args : Args) : Hash(Symbol, Value)
      result = arguments(args)
      result[:type] = "_doc"
      result
    end

    # `indices.refresh` without an index raises in the client (#361), so ask for all of them.
    private def self.refresh_arguments(args : Args) : Hash(Symbol, Value)
      result = arguments(args)
      result[:index] = "_all" unless result.has_key?(:index)
      result
    end
  end
end
