require "json"
require "../errors"
require "../api/namespace/common"
require "../api/namespace/esql"
require "../types/decoding"
require "./common"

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

      # Raised by `ESQL.async_query` when its overall `timeout` passes. `id` is the async
      # query id; the query has been deleted unless `keep_on_completion` was requested.
      class AsyncQueryTimeoutError < Elasticsearch::Error
        getter id : String

        def initialize(@id : String, timeout : Time::Span)
          super("ES|QL async query #{@id} was still running after #{timeout}")
        end
      end

      # Runs an async ES|QL query (Elasticsearch 8.13+) to completion and returns the final
      # JSON response, which works with `to_records`. `arguments` are those of
      # `client.esql.async_query`.
      #
      # While the query runs, `async_query_get` is called with a
      # `wait_for_completion_timeout` of `poll_wait`, so the server does the waiting. Keep
      # `poll_wait` below the client's `:request_timeout`, if one is set.
      #
      # `timeout` limits the whole run and raises `AsyncQueryTimeoutError`. It is checked
      # between requests: a `wait_for_completion_timeout` of your own for the first request
      # (default here: at most 1s) or a slow connection can make the call last longer.
      #
      # The stored query is deleted on success, timeout and error, unless
      # `keep_on_completion` was requested. A failed delete is only logged.
      #
      # `:ignore` is not used, so error responses raise. Raises `ArgumentError` for a
      # `:format` other than JSON.
      #
      # ```
      # response = Elasticsearch::Helpers::ESQL.async_query(client,
      #   {:body => {"query" => "FROM idx | LIMIT 10"}}, timeout: 5.minutes)
      # Elasticsearch::Helpers::ESQL.to_records(response)[:records]
      # ```
      def self.async_query(client : Elasticsearch::API::Client, arguments : Hash, *,
                           timeout : Time::Span? = nil, poll_wait : Time::Span = 10.seconds) : JSON::Any
        format = arguments[:format]?
        unless format.nil? || format.to_s.downcase == "json"
          raise ArgumentError.new("Argument 'format' must be json")
        end
        raise ArgumentError.new("Argument 'poll_wait' must be positive") unless poll_wait > Time::Span.zero

        # A copy that also takes the String values added here.
        submit = {} of Symbol => typeof(arguments.first_value) | String
        arguments.each { |key, value| submit[key] = value }
        submit.delete(:ignore)
        body = submit[:body]?
        keep = (submit[:keep_on_completion]?.try(&.to_s) || body_value(body, "keep_on_completion")) == "true"
        if timeout && !submit.has_key?(:wait_for_completion_timeout) && !body_value(body, "wait_for_completion_timeout")
          submit[:wait_for_completion_timeout] = milliseconds(Math.max(Time::Span.zero, Math.min(timeout, 1.second)))
        end
        # Options of the request itself also apply to the polls and the delete.
        options = submit.select { |key, _| key == :opaque_id || key == :request_timeout }
        get_options = submit.select { |key, _| key == :drop_null_columns || key == :filter_path }.merge(options)

        started = Helpers.now
        response = client.esql.async_query(submit).as(JSON::Any)
        id = response["id"]?.try(&.as_s)
        begin
          while response["is_running"].as_bool
            raise Elasticsearch::Error.new("ES|QL async query is running but has no id") unless id
            wait = poll_wait
            if timeout
              left = timeout - (Helpers.now - started)
              raise AsyncQueryTimeoutError.new(id, timeout) unless left > Time::Span.zero
              wait = Math.min(wait, left)
            end
            poll = get_options.merge({:id => id, :wait_for_completion_timeout => milliseconds(wait)})
            response = client.esql.async_query_get(poll).as(JSON::Any)
          end
          response
        ensure
          delete_async_query(client, options.merge({:id => id})) if id && !keep
        end
      end

      private def self.delete_async_query(client, arguments) : Nil
        client.esql.async_query_delete(arguments)
      rescue ex
        # Must not replace the result or the error of the query.
        Elasticsearch::Log.warn(exception: ex) { "Failed to delete ES|QL async query #{arguments[:id]}" }
      end

      # The value of a top-level body field as text, or nil. A String body is read with a
      # pull parser, as `JSON.parse` rejects integers above `Int64::MAX`.
      private def self.body_value(body, name : String) : String?
        case body
        when Nil
          nil
        when String
          value = nil
          pull = JSON::PullParser.new(body)
          pull.read_object { |key| key == name ? (value = pull.read_raw) : pull.skip }
          value.try(&.strip('"'))
        else
          Elasticsearch::API::Esql.body_fields(body).try(&.[name]?).try(&.text.strip('"'))
        end
      end

      private def self.milliseconds(span : Time::Span) : String
        "#{span.total_milliseconds.ceil.to_i64}ms"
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
            Elasticsearch::Types::Decoding.decode(T, record.to_json)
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
