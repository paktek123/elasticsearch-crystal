module Elasticsearch
  module API
    module Esql
      module Actions; end

      # An already serialized JSON value, so that changing a body never parses it
      # (`JSON.parse` rejects integers above `Int64::MAX`).
      #
      # :nodoc:
      record RawJSON, text : String do
        def to_json(json : JSON::Builder) : Nil
          json.raw(text)
        end
      end

      # The top-level fields of *body* in a new Hash, or `nil` if it is not a JSON object.
      #
      # :nodoc:
      def self.body_fields(body) : Hash(String, RawJSON)?
        object = body.is_a?(Hash) || body.is_a?(NamedTuple) ? body : JSON.parse(body.to_json).as_h?
        return unless object
        fields = {} of String => RawJSON
        object.each { |key, value| fields[key.to_s] = RawJSON.new(value.to_json) }
        fields
      end

      # Returns *body* with the `:query` argument (an `Elasticsearch::ESQL::Query`
      # or a `String`) added as its `query` field.
      #
      # :nodoc:
      def self.body_with_query(body, query)
        return body if query.nil?
        unless query.is_a?(Elasticsearch::ESQL::Query | String)
          raise ArgumentError.new("Argument 'query' must be an ES|QL query or a String")
        end
        hash = body.nil? ? {} of String => RawJSON : body_fields(body)
        raise ArgumentError.new("Argument 'body' must be a Hash") unless hash
        raise ArgumentError.new("Pass the query as 'query' or in 'body', not both") if hash.has_key?("query")
        hash["query"] = RawJSON.new(query.to_s.to_json)
        hash
      end

      # Convert a JSON ES|QL response (`columns` + row-oriented `values`) into
      # an array of hashes keyed by column name.
      #
      # Not applicable to `columnar: true` responses, where `values` is
      # organised per column instead of per row.
      #
      def self.to_hashes(response : JSON::Any) : Array(Hash(String, JSON::Any))
        unless response.as_h?.try(&.has_key?("columns")) && response["values"]?
          raise ArgumentError.new("Not an ES|QL result: expected 'columns' and 'values' in the response, got #{response.raw.class} with keys: #{response.as_h?.try(&.keys.join(", ")) || "none"}")
        end
        names = response["columns"].as_a.map { |column| column["name"].as_s }
        response["values"].as_a.map do |row|
          hash = {} of String => JSON::Any
          row.as_a.each_with_index { |value, i| hash[names[i]] = value }
          hash
        end
      end

      # Client for the "esql" namespace (includes the {Esql::Actions} methods)
      #
      class EsqlClient < Common::Client
        include Esql::Actions

        # See {Esql.to_hashes}
        def to_hashes(response : JSON::Any) : Array(Hash(String, JSON::Any))
          Esql.to_hashes(response)
        end

        # Runs a JSON ES|QL query and returns its columns and records. Takes the
        # same arguments as `query`; a `"columnar": true` body is handled.
        #
        # The result does not include `is_partial`, and the server allows partial
        # results by default. To detect them, call `query`, check `is_partial`,
        # then pass the response to `to_records`; or pass
        # `:allow_partial_results => false` (8.19 / 9.x).
        #
        # See `Elasticsearch::Helpers::ESQL.to_records`.
        def query_records(arguments = {} of Symbol => String)
          response = query(arguments)
          Elasticsearch::Helpers::ESQL.to_records(response, columnar: columnar?(arguments))
        end

        # Runs a JSON ES|QL query and returns one `T` per row. Takes the same
        # arguments as `query`; a `"columnar": true` body is handled.
        #
        # As with `query_records`, partial results are not detected.
        #
        # See `Elasticsearch::Helpers::ESQL.to_records_as`.
        def query_records_as(type : T.class, arguments = {} of Symbol => String) : Array(T) forall T
          response = query(arguments)
          Elasticsearch::Helpers::ESQL.to_records_as(T, response, columnar: columnar?(arguments))
        end

        private def columnar?(arguments) : Bool
          Esql.body_fields(arguments[:body]?).try(&.["columnar"]?).try(&.text) == "true"
        end
      end
    end
  end
end
