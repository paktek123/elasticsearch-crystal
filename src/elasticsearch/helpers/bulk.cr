require "json"

require "../api/namespace/common"
require "./common"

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

    # Raised when the whole bulk request fails with a non-2xx status other than
    # 429, once any retries for it (`retry_on_status`) have run out. The body is
    # kept in full on `body`; the message carries only a truncated copy. Error
    # bodies may echo document content, so take care when logging them.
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
    # `routing` is the custom routing value of the document, if any.
    #
    # The other named arguments are the per-item metadata of `_bulk`; those left
    # nil are not sent. Raises ArgumentError if the op does not support one:
    # `if_seq_no` and `if_primary_term` are not for `create`, `version` and
    # `version_type` not for `create` or `update`, `pipeline` and `require_alias`
    # not for `delete`, `retry_on_conflict` is only for `update`,
    # `require_data_stream` and `dynamic_templates` only for `index` and `create`.
    # `if_seq_no` and `if_primary_term` must be given together, else ArgumentError.
    struct BulkAction
      getter op : String
      getter index : String?
      getter id : String?
      getter source_json : String?
      getter routing : String?
      getter if_seq_no : Int64?
      getter if_primary_term : Int64?
      getter version : Int64?
      getter version_type : String?
      getter pipeline : String?
      getter require_alias : Bool?
      getter require_data_stream : Bool?
      getter retry_on_conflict : Int32?
      getter dynamic_templates : Hash(String, String)?

      def initialize(@op : String, @index : String? = nil, @id : String? = nil, source = nil,
                     @routing : String? = nil, *,
                     if_seq_no : Int? = nil, if_primary_term : Int? = nil,
                     version : Int? = nil, @version_type : String? = nil,
                     @pipeline : String? = nil, @require_alias : Bool? = nil,
                     @require_data_stream : Bool? = nil, retry_on_conflict : Int? = nil,
                     @dynamic_templates : Hash(String, String)? = nil)
        unless {"index", "create", "update", "delete"}.includes?(@op)
          raise ArgumentError.new("Invalid bulk op: #{@op}")
        end
        if @op == "delete" && !source.nil?
          raise ArgumentError.new("Bulk delete takes no source")
        end
        if @op != "delete" && source.nil?
          raise ArgumentError.new("Bulk #{@op} requires a source")
        end
        reject_option("if_seq_no", if_seq_no, @op == "create")
        reject_option("if_primary_term", if_primary_term, @op == "create")
        reject_option("version", version, {"create", "update"}.includes?(@op))
        reject_option("version_type", @version_type, {"create", "update"}.includes?(@op))
        reject_option("pipeline", @pipeline, @op == "delete")
        reject_option("require_alias", @require_alias, @op == "delete")
        reject_option("retry_on_conflict", retry_on_conflict, @op != "update")
        reject_option("require_data_stream", @require_data_stream, !{"index", "create"}.includes?(@op))
        reject_option("dynamic_templates", @dynamic_templates, !{"index", "create"}.includes?(@op))
        if if_seq_no.nil? != if_primary_term.nil?
          raise ArgumentError.new("Bulk if_seq_no and if_primary_term must be given together")
        end
        @if_seq_no = if_seq_no.try(&.to_i64)
        @if_primary_term = if_primary_term.try(&.to_i64)
        @version = version.try(&.to_i64)
        @retry_on_conflict = retry_on_conflict.try(&.to_i32)
        @source_json = source.nil? ? nil : source.to_json
      end

      private def reject_option(name : String, value, unsupported : Bool) : Nil
        if unsupported && !value.nil?
          raise ArgumentError.new("Bulk #{@op} does not support #{name}")
        end
      end
    end

    struct BulkResult
      getter success_count : Int32
      getter errors : Array(JSON::Any)

      def initialize(@success_count : Int32, @errors : Array(JSON::Any))
      end
    end

    # Chunked, NDJSON-based bulk indexing with per-item error handling and
    # retry of rejected items. The NDJSON body is built here (the `bulk`
    # action itself does not produce NDJSON, see #31).
    #
    # With `concurrency` above 1, up to that many chunks are sent at once, each by
    # its own fiber, so chunks may be applied in any order. Only the fiber calling
    # `run`/`consume` updates the totals, calls the callbacks and raises errors.
    #
    # Once a chunk is finished, retries included, `on_success` is called with each
    # successful action and its response item (e.g. `{"index" => {"_id" => ...}}`),
    # then `on_flush` with the running success and failure counts. A chunk whose
    # request failed gets no `on_flush`. An exception raised by a callback stops
    # the run; no callback is called after it, and it is raised to the caller once
    # the requests in flight have finished.
    #
    # `routing`, `timeout`, `wait_for_active_shards`, `require_alias` and
    # `require_data_stream` are sent as query parameters of each `_bulk` request
    # when set.
    #
    # Failed items, and whole requests, with a status in `retry_on_status` are
    # retried up to `max_retries` times. Retrying a status other than 429 may
    # repeat a write that was already applied, for example creating a duplicate
    # document when ids are generated by Elasticsearch.
    #
    # `refresh_on_completion` refreshes an index once, after the last chunk of a
    # `run`/`consume` that does not raise: `true` for the default `index`, or an
    # index name. Raises ArgumentError if there is no name to refresh.
    class BulkIndexer
      # The index refreshed on completion, if any.
      @refresh_index : String?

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
                     @flush_interval : Time::Span? = nil,
                     @concurrency : Int32 = 1,
                     @on_success : Proc(BulkAction, JSON::Any, Nil)? = nil,
                     @on_flush : Proc(Int32, Int32, Nil)? = nil,
                     @routing : String? = nil,
                     @timeout : String? = nil,
                     @wait_for_active_shards : (Int32 | String)? = nil,
                     @require_alias : Bool? = nil,
                     @require_data_stream : Bool? = nil,
                     @retry_on_status : Array(Int32) = [429],
                     refresh_on_completion : Bool | String = false)
        raise ArgumentError.new("concurrency must be at least 1") if @concurrency < 1
        @refresh_index = case refresh_on_completion
                         in String then refresh_on_completion
                         in Bool   then refresh_on_completion ? @index || "" : nil
                         end
        if @refresh_index.try(&.blank?)
          raise ArgumentError.new("refresh_on_completion needs an index name or a default index")
        end
      end

      # Index everything in `actions`, returning `{success_count, errors}`.
      def run(actions : Enumerable(BulkAction)) : BulkResult
        state = State.new(@concurrency, @on_success, @on_flush)
        buffer = Buffer.new
        begin
          actions.each do |action|
            poll(state)
            break if state.stopped?
            if flushed = add(buffer, action)
              dispatch(flushed, state)
              break if state.stopped?
            end
          end
          dispatch(buffer.take, state) unless state.stopped? || buffer.empty?
        ensure
          # also when reading `actions` raised: leave no request in flight
          drain(state)
        end
        complete(state)
      end

      # Consume `channel` until it is closed. If `flush_interval` is set, a
      # partially filled chunk is flushed after that long without new actions.
      def consume(channel : Channel(BulkAction)) : BulkResult
        state = State.new(@concurrency, @on_success, @on_flush)
        buffer = Buffer.new
        interval = @flush_interval
        # Fixed schedule: the deadline moves only when a flush happens, not on
        # every received action.
        deadline = interval ? now + interval : nil
        begin
          until state.stopped?
            action = nil
            # Outcomes are awaited along with actions, so that a failure is
            # raised even while the channel is idle. None arrive with concurrency 1.
            if interval && deadline
              remaining = deadline - now
              if remaining <= Time::Span.zero
                dispatch(buffer.take, state) unless buffer.empty?
                deadline = now + interval
                next
              end
              timed_out = false
              select
              when outcome = state.results.receive
                settle(outcome, state)
                next
              when a = channel.receive?
                action = a
              when timeout(remaining)
                timed_out = true
              end
              if timed_out
                dispatch(buffer.take, state) unless buffer.empty?
                deadline = now + interval
                next
              end
            else
              select
              when outcome = state.results.receive
                settle(outcome, state)
                next
              when a = channel.receive?
                action = a
              end
            end
            break if action.nil?
            if flushed = add(buffer, action)
              dispatch(flushed, state)
              deadline = now + interval if interval
            end
          end
          dispatch(buffer.take, state) unless state.stopped? || buffer.empty?
        ensure
          drain(state)
        end
        complete(state)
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
                if routing = action.routing
                  json.field "routing", routing
                end
                unless (value = action.if_seq_no).nil?
                  json.field "if_seq_no", value
                end
                unless (value = action.if_primary_term).nil?
                  json.field "if_primary_term", value
                end
                unless (value = action.version).nil?
                  json.field "version", value
                end
                unless (value = action.version_type).nil?
                  json.field "version_type", value
                end
                unless (value = action.pipeline).nil?
                  json.field "pipeline", value
                end
                unless (value = action.require_alias).nil?
                  json.field "require_alias", value
                end
                unless (value = action.require_data_stream).nil?
                  json.field "require_data_stream", value
                end
                unless (value = action.retry_on_conflict).nil?
                  json.field "retry_on_conflict", value
                end
                unless (value = action.dynamic_templates).nil?
                  json.field "dynamic_templates", value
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

      private def now
        Helpers.now
      end

      # The totals of a finished run; `state.result` raises if it failed, in
      # which case nothing is refreshed.
      private def complete(state : State) : BulkResult
        result = state.result
        @refresh_index.try { |index| @client.indices.refresh({:index => index}) }
        result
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

      # Sends `chunk` here, or with `concurrency` above 1 in a new fiber, first
      # waiting for one of those in flight to finish if all are busy.
      private def dispatch(chunk : Chunk, state : State) : Nil
        return state.record(deliver(chunk), @raise_on_error) if @concurrency == 1
        while state.in_flight >= @concurrency
          settle(state.results.receive, state)
        end
        poll(state)
        return if state.stopped?
        state.in_flight += 1
        results = state.results
        spawn do
          results.send(deliver(chunk)) # buffered, never blocks
        end
        Fiber.yield # let the request start before reading more actions
      end

      private def settle(outcome : Delivery, state : State) : Nil
        state.in_flight -= 1
        state.record(outcome, @raise_on_error)
      end

      # Records the outcomes that are already there, without waiting.
      private def poll(state : State) : Nil
        while state.in_flight > 0
          select
          when outcome = state.results.receive
            settle(outcome, state)
          else
            break
          end
        end
      end

      private def drain(state : State) : Nil
        while state.in_flight > 0
          settle(state.results.receive, state)
        end
      end

      # Sends one chunk, retrying as set by `retry_on_status`. Runs in a worker fiber
      # when `concurrency` is above 1, so it must not touch shared totals.
      # Does not raise: a failure is returned along with what succeeded before it.
      private def deliver(chunk : Chunk) : Delivery
        delivery = Delivery.new
        pending = chunk
        attempt = 0
        begin
          loop do
            retry, rejected, ok, other = send_chunk(pending, delivery.succeeded, attempt >= @max_retries)
            delivery.success_count += ok
            delivery.failed.concat(other)
            if retry.empty? || attempt >= @max_retries
              # items still rejected after the last attempt are errors
              delivery.failed.concat(rejected)
              break
            end
            sleep_for(backoff(attempt))
            attempt += 1
            pending = retry
          end
        rescue ex
          delivery.exception = ex
        end
        delivery
      end

      # Sends one chunk. Returns the chunk of items to retry, their response
      # items, the ok count and the other (non-retryable) failed items. Successful
      # items are appended to `succeeded`, only if `on_success` wants them.
      private def send_chunk(chunk : Chunk, succeeded : Array({BulkAction, JSON::Any}), last_attempt : Bool) : {Chunk, Array(JSON::Any), Int32, Array(JSON::Any)}
        status, body = send_bulk(chunk.body)
        retry = Buffer.new
        rejected = [] of JSON::Any
        failed = [] of JSON::Any
        ok = 0
        unless status >= 200 && status < 300
          retryable = @retry_on_status.includes?(status)
          # A 429 is never raised: its items are reported as failed
          unless status == 429 || (retryable && !last_attempt)
            raise BulkRequestError.new(status, body)
          end
          chunk.actions.each_with_index do |a, i|
            item = JSON.parse(%({"#{a.op}":{"status":#{status},"error":"request rejected"}}))
            if retryable
              retry.push(a, chunk.lines[i])
              rejected << item
            else
              failed << item
            end
          end
          return {retry.take, rejected, ok, failed}
        end
        JSON.parse(body)["items"].as_a.each_with_index do |item, i|
          item_status = item.as_h.values.first["status"].as_i
          if item_status >= 200 && item_status < 300
            ok += 1
            succeeded << {chunk.actions[i], item} if @on_success
          elsif @retry_on_status.includes?(item_status)
            retry.push(chunk.actions[i], chunk.lines[i])
            rejected << item
          else
            failed << item
          end
        end
        {retry.take, rejected, ok, failed}
      end

      private def backoff(attempt : Int32) : Time::Span
        Helpers.backoff(attempt, @initial_backoff, @max_backoff)
      end

      # Path of the bulk request, relative to the client's base URL (scheme, host,
      # port, TLS and credentials come from the client itself).
      protected def bulk_path : String
        if index = @index
          "#{Elasticsearch::API::Utils.__path_segment(index)}/_bulk"
        else
          "_bulk"
        end
      end

      # Query parameters of the bulk request.
      protected def bulk_params : Hash(String, String)
        params = {} of String => String
        @refresh.try { |v| params["refresh"] = v }
        @pipeline.try { |v| params["pipeline"] = v }
        @routing.try { |v| params["routing"] = v }
        @timeout.try { |v| params["timeout"] = v }
        @wait_for_active_shards.try { |v| params["wait_for_active_shards"] = v.to_s }
        # `try` would skip false, which is sent as given
        unless (value = @require_alias).nil?
          params["require_alias"] = value.to_s
        end
        unless (value = @require_data_stream).nil?
          params["require_data_stream"] = value.to_s
        end
        params
      end

      # Call boundary for the network: POSTs an NDJSON body through the client's
      # transport (so base URL, TLS, auth, pooling and timeouts are the client's),
      # returns {status, body}. Error statuses are returned, not raised, so that
      # they can be retried. Overridden in specs.
      protected def send_bulk(body : String) : {Int32, String}
        response = @client.perform_request("POST", bulk_path, bulk_params, body, nil, nil, ndjson: true)
        {response.status, body_text(response.body)}
      rescue ex : Elasticsearch::ApiError
        {ex.status, body_text(ex.body)}
      end

      # The transport parses JSON responses; turn the body back into JSON text.
      # (`JSON::Any#to_s` is Crystal's inspect format, not JSON.)
      protected def body_text(body : JSON::Any | String) : String
        body.is_a?(String) ? body : body.to_json
      end

      protected def sleep_for(span : Time::Span) : Nil
        sleep span
      end

      # What sending a chunk gave.
      private class Delivery
        property success_count = 0
        getter failed = [] of JSON::Any
        getter succeeded = [] of {BulkAction, JSON::Any}
        # The exception that ended the delivery, if any.
        property exception : Exception?
      end

      # Totals of one `run`/`consume`, only touched by the calling fiber.
      private class State
        property in_flight = 0
        getter results : Channel(Delivery)
        # True once a failure means that no further chunks are to be sent.
        getter? stopped = false

        def initialize(concurrency : Int32,
                       @on_success : Proc(BulkAction, JSON::Any, Nil)?,
                       @on_flush : Proc(Int32, Int32, Nil)?)
          @results = Channel(Delivery).new(concurrency)
          @success_count = 0
          @errors = [] of JSON::Any
          @exception = nil.as(Exception?)
          @callback_exception = nil.as(Exception?)
        end

        # Adds a delivered chunk to the totals and calls the callbacks. The first
        # failed request is the one raised.
        def record(delivery : Delivery, raise_on_error : Bool) : Nil
          @success_count += delivery.success_count
          @errors.concat(delivery.failed)
          if exception = delivery.exception
            @exception = exception unless stopped?
            @stopped = true
          elsif raise_on_error && !delivery.failed.empty?
            @stopped = true
          end
          notify(delivery)
        end

        # Keeps what a callback raises, so that `drain` still runs to the end.
        private def notify(delivery : Delivery) : Nil
          return if @callback_exception
          if on_success = @on_success
            delivery.succeeded.each { |(action, item)| on_success.call(action, item) }
          end
          @on_flush.try(&.call(@success_count, @errors.size)) unless delivery.exception
        rescue ex
          @callback_exception = ex
          @stopped = true
        end

        # The totals, or raises the failure that stopped the run.
        def result : BulkResult
          @callback_exception.try { |ex| raise ex }
          if stopped?
            raise @exception || BulkIndexError.new(@errors, @success_count)
          end
          BulkResult.new(@success_count, @errors)
        end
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
