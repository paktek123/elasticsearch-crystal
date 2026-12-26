require "json"

module Elasticsearch
  module Helpers
    # Helpers for ES|QL responses (Elasticsearch 8.11+).
    module ESQL
      # Raised by `to_records_as` when a row does not fit the requested type.
      class RowError < ArgumentError
        # Zero-based index of the row.
        getter row : Int32

        def initialize(message : String, @row : Int32, cause : Exception)
          super(message)
          @cause = cause
        end
      end

      # Turns a JSON ES|QL response into its column list and one Hash per row,
      # keyed by column name.
      #
      # Pass `columnar: true` for responses to a `"columnar": true` query, where
      # `values` holds one array per column. The response does not say which
      # layout it uses, so it cannot be detected. Leaving the flag out for a
      # columnar response raises `ArgumentError` only when the row and column
      # counts differ; when they are equal the data is silently transposed.
      #
      # For async queries, check that `is_running` is `false` first: a
      # still-running result can have empty `columns` and `values`, which gives
      # zero records.
      #
      # The result does not include `is_partial`. To detect partial results,
      # check `response["is_partial"]?` before converting, or run the query with
      # `:allow_partial_results => false` (8.19 / 9.x).
      #
      # With `drop_null_columns`, the dropped columns are only listed in
      # `all_columns`; the result follows `columns`, which matches `values`.
      #
      # Raises `ArgumentError` if `response` is not an ES|QL JSON response.
      #
      # ```
      # response = client.esql.query({:body => {"query" => "FROM idx | KEEP a, b"}})
      # result = Elasticsearch::Helpers::ESQL.to_records(response)
      # result[:records].first["a"]
      # ```
      def self.to_records(response : JSON::Any, *, columnar : Bool = false) : NamedTuple(columns: Array(JSON::Any), records: Array(Hash(String, JSON::Any)))
        columns = response.as_h?.try(&.["columns"]?).try(&.as_a?)
        values = response.as_h?.try(&.["values"]?).try(&.as_a?)
        invalid("expected 'columns' and 'values' arrays") unless columns && values

        names = columns.map do |column|
          column.as_h?.try(&.["name"]?).try(&.as_s?) || invalid("every column needs a 'name'")
        end
        arrays = values.map { |value| value.as_a? || invalid("'values' must contain arrays") }

        if columnar
          rows = arrays.first?.try(&.size) || 0
          unless arrays.empty? || (arrays.size == names.size && arrays.all? { |a| a.size == rows })
            invalid("columnar 'values' needs one array per column, all of the same length")
          end
          arrays = Array.new(rows) { |row| arrays.map { |column| column[row] } }
        elsif arrays.any? { |row| row.size != names.size }
          invalid("every row needs one value per column (for a columnar response pass columnar: true)")
        end

        records = arrays.map do |row|
          record = {} of String => JSON::Any
          names.each_with_index { |name, i| record[name] = row[i] }
          record
        end

        {columns: columns, records: records}
      end

      # Like `to_records`, but returns one `T` per row. `T` is a type that reads
      # itself from a JSON object, usually by including `JSON::Serializable`.
      #
      # Column names are matched as plain keys, so map a dotted column with
      # `@[JSON::Field(key: "host.name")]`. A nilable property accepts a null or
      # missing column, and columns that `T` does not declare are ignored. A
      # multi-valued field is returned by ES|QL as an array.
      #
      # Raises `ArgumentError` if `response` is not an ES|QL JSON response. A row
      # that does not fit `T` raises `RowError`, an `ArgumentError` whose message
      # gives the zero-based row index and the cause.
      #
      # ```
      # struct Host
      #   include JSON::Serializable
      #
      #   @[JSON::Field(key: "host.name")]
      #   getter name : String
      # end
      #
      # response = client.esql.query({:body => {"query" => "FROM idx | KEEP host.name"}})
      # hosts = Elasticsearch::Helpers::ESQL.to_records_as(Host, response)
      # ```
      def self.to_records_as(type : T.class, response, *, columnar : Bool = false) : Array(T) forall T
        to_records(response, columnar: columnar)[:records].map_with_index do |record, row|
          begin
            T.from_json(record.to_json)
          rescue ex
            raise RowError.new("ES|QL row #{row} does not fit #{T}: #{ex.message}", row, ex)
          end
        end
      end

      # A String response (csv, tsv, txt) is not supported.
      def self.to_records(response : String, *, columnar : Bool = false) : NoReturn
        invalid("got String; only the JSON format is supported")
      end

      private def self.invalid(reason : String) : NoReturn
        raise ArgumentError.new("Not an ES|QL JSON response: #{reason}")
      end
    end
  end
end
