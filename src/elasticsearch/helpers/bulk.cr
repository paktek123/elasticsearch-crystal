require "http/client"
require "json"

require "../api/namespace/common"

module Elasticsearch
  module Helpers
    # Raised when one or more bulk items failed and `raise_on_error` is true.
    class BulkIndexError < Exception
      getter errors : Array(JSON::Any)
      getter success_count : Int32

      def initialize(@errors : Array(JSON::Any), @success_count : Int32)
        super("#{@errors.size} bulk item(s) failed")
      end
    end

    # Raised when the whole bulk request fails with a non-2xx status (other than
    # 429, which is retried). The body is kept in full on `body`; the message
    # carries only a truncated copy. Error bodies may echo document content, so
    # take care when logging them.
    class BulkRequestError < Exception
      MAX_MESSAGE_BODY = 1024

      getter status : Int32
      getter body : String

      def initialize(@status : Int32, @body : String)
        shown = @body.size > MAX_MESSAGE_BODY ? "#{@body[0, MAX_MESSAGE_BODY]}... (truncated)" : @body
        super("Bulk request failed with status #{@status}: #{shown}")
      end
    end

    # A single bulk action: `op` is one of index, create, update or delete.
    # `source` is serialized with `to_json`; for `update` pass the update body,
    # e.g. `{"doc" => {...}}`. `delete` takes no source; the other ops require one.
    # Raises ArgumentError otherwise, as a mismatch would misalign the NDJSON body.
    struct BulkAction
      getter op : String
      getter index : String?
      getter id : String?
      getter source_json : String?

      def initialize(@op : String, @index : String? = nil, @id : String? = nil, source = nil)
        unless {"index", "create", "update", "delete"}.includes?(@op)
          raise ArgumentError.new("Invalid bulk op: #{@op}")
        end
        if @op == "delete" && !source.nil?
          raise ArgumentError.new("Bulk delete takes no source")
        end
        if @op != "delete" && source.nil?
          raise ArgumentError.new("Bulk #{@op} requires a source")
        end
        @source_json = source.nil? ? nil : source.to_json
      end
    end

    struct BulkResult
      getter success_count : Int32
      getter errors : Array(JSON::Any)

      def initialize(@success_count : Int32, @errors : Array(JSON::Any))
      end
    end

    # Chunked, NDJSON-based bulk indexing with per-item error handling and
    # retry of 429-rejected items. The NDJSON body is built here (the `bulk`
    # action itself does not produce NDJSON, see #31).
    class BulkIndexer
      def initialize(@client : Elasticsearch::API::Client,
                     @index : String? = nil,
                     @chunk_size : Int32 = 500,
                     @max_chunk_bytes : Int32 = 100 * 1024 * 1024,
                     @refresh : String? = nil,
                     @pipeline : String? = nil,
                     @raise_on_error : Bool = true,
                     @max_retries : Int32 = 0,
                     @initial_backoff : Time::Span = 2.seconds,
                     @max_backoff : Time::Span = 600.seconds,
                     @flush_interval : Time::Span? = nil)
      end

      # Index everything in `actions`, returning `{success_count, errors}`.
      def run(actions : Enumerable(BulkAction)) : BulkResult
        state = State.new
        buffer = Buffer.new
        actions.each do |action|
          if flushed = add(buffer, action)
            process(flushed, state)
          end
        end
        process(buffer.take, state) unless buffer.empty?
        BulkResult.new(state.success_count, state.errors)
      end

      # Consume `channel` until it is closed. If `flush_interval` is set, a
      # partially filled chunk is flushed after that long without new actions.
      def consume(channel : Channel(BulkAction)) : BulkResult
        state = State.new
        buffer = Buffer.new
        interval = @flush_interval
        # Fixed schedule: the deadline moves only when a flush happens, not on
        # every received action.
        deadline = interval ? Time.monotonic + interval : nil
        loop do
          if interval && deadline
            remaining = deadline - Time.monotonic
            if remaining <= Time::Span.zero
              process(buffer.take, state) unless buffer.empty?
              deadline = Time.monotonic + interval
              next
            end
            timed_out = false
            action = nil
            select
            when a = channel.receive?
              action = a
            when timeout(remaining)
              timed_out = true
            end
            if timed_out
              process(buffer.take, state) unless buffer.empty?
              deadline = Time.monotonic + interval
              next
            end
          else
            action = channel.receive?
          end
          break if action.nil?
          if flushed = add(buffer, action)
            process(flushed, state)
            deadline = Time.monotonic + interval if interval
          end
        end
        process(buffer.take, state) unless buffer.empty?
        BulkResult.new(state.success_count, state.errors)
      end

      # Serialize an action to its NDJSON lines (meta line, then source line).
      def serialize(action : BulkAction) : String
        meta = JSON.build do |json|
          json.object do
            json.field action.op do
              json.object do
                if index = action.index
                  json.field "_index", index
                end
                if id = action.id
                  json.field "_id", id
                end
              end
            end
          end
        end
        String.build do |io|
          io << meta << '\n'
          if source = action.source_json
            io << source << '\n'
          end
        end
      end

      # Add an action to the buffer; returns a full chunk to send, if any.
      private def add(buffer : Buffer, action : BulkAction) : Chunk?
        line = serialize(action)
        flushed = nil
        if !buffer.empty? && (buffer.size >= @chunk_size || buffer.bytes + line.bytesize > @max_chunk_bytes)
          flushed = buffer.take
        end
        buffer.push(action, line)
        flushed
      end

      private def process(chunk : Chunk, state : State) : Nil
        pending = chunk
        attempt = 0
        failed = [] of JSON::Any
        loop do
          retry, rejected, ok, other = send_chunk(pending)
          state.success_count += ok
          failed.concat(other)
          if retry.empty? || attempt >= @max_retries
            # items still rejected with 429 after the last attempt are errors
            failed.concat(rejected)
            break
          end
          sleep_for(backoff(attempt))
          attempt += 1
          pending = retry
        end
        state.errors.concat(failed)
        if @raise_on_error && !failed.empty?
          raise BulkIndexError.new(state.errors, state.success_count)
        end
      end

      # Sends one chunk. Returns the chunk of 429-rejected items, their response
      # items, the ok count and the other (non-retryable) failed items.
      private def send_chunk(chunk : Chunk) : {Chunk, Array(JSON::Any), Int32, Array(JSON::Any)}
        status, body = send_bulk(chunk.body)
        retry = Buffer.new
        rejected = [] of JSON::Any
        failed = [] of JSON::Any
        ok = 0
        if status == 429
          chunk.actions.each_with_index do |a, i|
            retry.push(a, chunk.lines[i])
            rejected << JSON.parse(%({"#{a.op}":{"status":429,"error":"request rejected"}}))
          end
          return {retry.take, rejected, ok, failed}
        end
        unless status >= 200 && status < 300
          raise BulkRequestError.new(status, body)
        end
        JSON.parse(body)["items"].as_a.each_with_index do |item, i|
          item_status = item.as_h.values.first["status"].as_i
          if item_status >= 200 && item_status < 300
            ok += 1
          elsif item_status == 429
            retry.push(chunk.actions[i], chunk.lines[i])
            rejected << item
          else
            failed << item
          end
        end
        {retry.take, rejected, ok, failed}
      end

      private def backoff(attempt : Int32) : Time::Span
        # 2 ** attempt would overflow Int32 for large attempt counts
        return @max_backoff if attempt >= 30
        span = @initial_backoff * (1_i64 << attempt)
        span > @max_backoff ? @max_backoff : span
      end

      # Builds the request target for a bulk POST: scheme, host, port, path and
      # the refresh/pipeline query string.
      protected def bulk_url : String
        settings = @client.settings
        scheme = settings[:scheme]?.try(&.to_s) || "http"
        path = if index = @index
                 "/#{URI.encode_www_form(index, space_to_plus: false)}/_bulk"
               else
                 "/_bulk"
               end
        params = HTTP::Params.new
        @refresh.try { |v| params["refresh"] = v }
        @pipeline.try { |v| params["pipeline"] = v }
        query = params.empty? ? "" : "?#{params}"
        "#{scheme}://#{settings[:host]}:#{settings[:port]}#{path}#{query}"
      end

      # Call boundary for the network: POSTs an NDJSON body, returns {status, body}.
      # Overridden in specs. Sends the request itself because `perform_request`
      # always JSON-encodes the body. Headers come from the client's
      # `build_headers` (client `:headers` such as auth, User-Agent), with the
      # content type switched to NDJSON.
      # TODO(#31, #32): move onto the client's NDJSON transport path once it
      # exists, so connection handling (TLS, auth, timeouts) is shared.
      protected def send_bulk(body : String) : {Int32, String}
        headers = @client.build_headers
        headers["Content-Type"] = "application/x-ndjson"
        response = HTTP::Client.post(bulk_url, headers: headers, body: body)
        {response.status_code, response.body}
      end

      protected def sleep_for(span : Time::Span) : Nil
        sleep span
      end

      private class State
        property success_count = 0
        getter errors = [] of JSON::Any
      end

      private class Chunk
        getter actions : Array(BulkAction)
        getter lines : Array(String)

        def initialize(@actions, @lines)
        end

        def empty? : Bool
          @actions.empty?
        end

        def body : String
          @lines.join
        end
      end

      private class Buffer
        getter bytes = 0

        def initialize
          @actions = [] of BulkAction
          @lines = [] of String
        end

        def size : Int32
          @actions.size
        end

        def empty? : Bool
          @actions.empty?
        end

        def push(action : BulkAction, line : String) : Nil
          @actions << action
          @lines << line
          @bytes += line.bytesize
        end

        def take : Chunk
          chunk = Chunk.new(@actions, @lines)
          @actions = [] of BulkAction
          @lines = [] of String
          @bytes = 0
          chunk
        end
      end
    end
  end
end
