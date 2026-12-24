require "json"

module Elasticsearch
  module Helpers
    # Helpers for ES|QL responses (Elasticsearch 8.11+).
    module ESQL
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
