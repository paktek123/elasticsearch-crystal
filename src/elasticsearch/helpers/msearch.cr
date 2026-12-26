require "json"

require "../api/namespace/common"
require "./common"

module Elasticsearch
  module Helpers
    # Raised by `MSearch#search` when its own search failed inside an otherwise
    # successful `_msearch` request. `body` is that item of the response.
    class MSearchItemError < Elasticsearch::ApiError
    end

    # Raised by `MSearch#search` once the helper has been closed.
    class MSearchClosedError < Elasticsearch::Error
      def initialize
        super("The msearch helper is closed")
      end
    end

    # Batches single searches made by concurrent fibers into `_msearch` requests.
    #
    # A batch is sent when `operations` searches are waiting, or `flush_interval`
    # after the oldest of them arrived, or on `close`. Batches are sent one at a
    # time: searches made while a request (or a retry backoff) is in progress wait
    # for the following one. Safe to share between fibers.
    #
    # ```
    # msearch = Elasticsearch::Helpers::MSearch.new(client, index: "my_index")
    # spawn { puts msearch.search({} of String => String, {query: {match: {title: "foo"}}}) }
    # # ...
    # msearch.close
    # ```
    class MSearch
      @queue = Deque(Pending).new
      @mutex = Mutex.new
      @wake = Channel(Nil).new(1)
      @done = Channel(Nil).new
      @closed = false

      # `index` is the default for searches whose header names none. Searches
      # rejected with 429 are retried up to `max_retries` times.
      def initialize(@client : Elasticsearch::API::Client,
                     @index : String? = nil,
                     @operations : Int32 = 5,
                     @flush_interval : Time::Span = 500.milliseconds,
                     @max_retries : Int32 = 0,
                     @initial_backoff : Time::Span = 2.seconds,
                     @max_backoff : Time::Span = 600.seconds)
        raise ArgumentError.new("Argument 'operations' must be positive") unless @operations > 0
        raise ArgumentError.new("Argument 'flush_interval' must be positive") unless @flush_interval > Time::Span.zero
        spawn run
      end

      # Queues a search and blocks the calling fiber until its response arrives.
      #
      # `header` and `body` are anything that serializes to a JSON object, or a
      # String of JSON. Raises `MSearchItemError` if this search failed, the error
      # of the request if the whole request failed, and `MSearchClosedError` after
      # `close`. If a request holding several searches is rejected with a 4xx other
      # than 401, 403 or 429, each search is sent again on its own.
      #
      # String input is parsed again, so an integer above Int64 in it raises
      # `JSON::ParseException`; pass such a value as a `UInt64` in a Hash instead.
      def search(header, body) : JSON::Any
        pending = Pending.new(ndjson_line(header), ndjson_line(body))
        @mutex.synchronize do
          raise MSearchClosedError.new if @closed
          @queue << pending
        end
        wake
        case result = pending.reply.receive
        in JSON::Any then result
        in Exception then raise result
        end
      end

      # Sends the searches still waiting and returns once all have been answered.
      # Later calls to `search` raise. Safe to call more than once.
      def close : Nil
        @mutex.synchronize { @closed = true }
        wake
        @done.receive?
      end

      protected def sleep_for(span : Time::Span) : Nil
        sleep span
      end

      # Parses String input here so that bad JSON fails its own caller, not the batch.
      private def ndjson_line(value) : String
        line = value.is_a?(String) ? JSON.parse(value).to_json : value.to_json
        raise ArgumentError.new("msearch header and body must be JSON objects") unless line.starts_with?('{')
        line
      end

      private def wake : Nil
        select
        when @wake.send(nil)
        else
          # a wake-up is already pending
        end
      end

      private def run : Nil
        loop do
          batch = nil
          remaining = nil
          stop = false
          @mutex.synchronize do
            if oldest = @queue.first?
              left = @flush_interval - (Helpers.now - oldest.queued_at)
              if @closed || @queue.size >= @operations || left <= Time::Span.zero
                batch = Array(Pending).new(Math.min(@queue.size, @operations)) { @queue.shift }
              else
                remaining = left
              end
            else
              stop = @closed
            end
          end

          if ready = batch
            process(ready)
          elsif stop
            break
          elsif wait = remaining
            select
            when @wake.receive
            when timeout(wait)
            end
          else
            @wake.receive
          end
        end
      ensure
        # Nobody may be left waiting, even if this fiber dies unexpectedly.
        @mutex.synchronize do
          @closed = true
          while pending = @queue.shift?
            pending.answer(MSearchClosedError.new)
          end
        end
        @done.close
      end

      private def process(batch : Array(Pending)) : Nil
        waiting = batch
        attempt = 0
        loop do
          rejected = send_batch(waiting)
          break if rejected.empty?
          if attempt >= @max_retries
            rejected.each { |(pending, error)| pending.answer(error) }
            break
          end
          sleep_for(Helpers.backoff(attempt, @initial_backoff, @max_backoff))
          attempt += 1
          waiting = rejected.map(&.[0])
        end
      rescue ex
        batch.each(&.answer(ex))
      end

      # Sends one `_msearch` request and answers every search except those rejected
      # with 429, which are returned with their errors. A rejected request may be the
      # fault of just one of its searches, so they are then sent one by one.
      private def send_batch(batch : Array(Pending)) : Array({Pending, Exception})
        rejected = [] of {Pending, Exception}
        args = {:body => batch.flat_map { |pending| [pending.header, pending.body] }}
        if index = @index
          args = args.merge({:index => index})
        end

        begin
          response = @client.msearch(args)
        rescue ex : Elasticsearch::ApiError
          if ex.status == 429
            batch.each { |pending| rejected << {pending, ex.as(Exception)} }
            return rejected
          end
          raise ex unless batch.size > 1 && resend_individually?(ex.status)
          return send_individually(batch)
        end

        items = response.as?(JSON::Any).try(&.as_h?).try(&.["responses"]?).try(&.as_a?)
        unless items
          raise Elasticsearch::Error.new("msearch returned a response without a JSON \"responses\" array")
        end
        unless items.size == batch.size
          raise Elasticsearch::Error.new("msearch returned #{items.size} responses for #{batch.size} searches")
        end

        batch.zip(items) do |pending, item|
          status = item["status"]?.try(&.as_i) || 200
          error = item["error"]?
          if error.nil? && status < 300
            pending.answer(item)
            next
          end
          details = error.try(&.as_h?)
          failure = MSearchItemError.new(status, item, details.try(&.["type"]?).try(&.as_s?),
            details.try(&.["reason"]?).try(&.as_s?))
          if status == 429
            rejected << {pending, failure.as(Exception)}
          else
            pending.answer(failure)
          end
        end
        rejected
      end

      # 401 and 403 are about the client's credentials, so they apply to every search.
      private def resend_individually?(status : Int32) : Bool
        400 <= status < 500 && status != 401 && status != 403
      end

      # Sends each search in a request of its own, so that a failure reaches only its
      # caller. Returns those rejected with 429, like `send_batch`.
      private def send_individually(batch : Array(Pending)) : Array({Pending, Exception})
        rejected = [] of {Pending, Exception}
        batch.each do |pending|
          rejected.concat(send_batch([pending]))
        rescue ex
          pending.answer(ex)
        end
        rejected
      end

      # A queued search and the channel its caller waits on.
      private class Pending
        getter header : String
        getter body : String
        getter queued_at : Instant = Helpers.now
        # Buffered, so that answering never blocks the flushing fiber.
        getter reply = Channel(JSON::Any | Exception).new(1)
        @answered = false

        def initialize(@header, @body)
        end

        def answer(result : JSON::Any | Exception) : Nil
          return if @answered
          @answered = true
          @reply.send(result)
        end
      end
    end
  end
end
