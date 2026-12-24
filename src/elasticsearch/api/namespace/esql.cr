module Elasticsearch
  module API
    module Esql
      module Actions; end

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
          columnar = JSON.parse(arguments[:body]?.to_json).as_h?.try(&.["columnar"]?).try(&.as_bool?)
          Elasticsearch::Helpers::ESQL.to_records(response, columnar: columnar || false)
        end
      end
    end
  end
end
