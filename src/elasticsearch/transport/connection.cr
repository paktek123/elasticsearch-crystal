require "http/client"
require "./limited_body"

module Elasticsearch
  module Transport
    # An `HTTP::Client` that knows whether a failed request was ever sent, and that
    # behaves on old Crystal versions as on new ones when a server hangs up.
    class Connection < HTTP::Client
      # The message of the bare `Exception` that Crystal 1.0 and 1.1 raise when the
      # server closes the connection without answering. Newer ones raise `IO::EOFError`.
      EOF_MESSAGE = "Unexpected end of http response"

      # Up to 1.6 the stdlib resends any request once when the response is empty, a sent
      # POST included, and 1.21+ resends some on a stale connection. Both are refused,
      # as the pool does that resend itself. 1.7 to 1.20 also resend after an
      # `IO::Error`; refusing that would hide errors of the block form, so they are
      # left alone except for requests that must be sent only once.
      LIMIT_RESEND = {{ compare_versions(Crystal::VERSION, "1.7.0") < 0 || compare_versions(Crystal::VERSION, "1.21.0") >= 0 }}

      # True when the last request failed because no connection could be opened.
      getter? unsent = false
      # When the pool got this connection back, on `NodePool.monotonic`.
      property idle_since : Time::Span?
      # Bytes a response body may have when it is read in full, nil for no limit. Not
      # applied to the block form of `exec`, where the caller reads the body.
      property max_response_size : Int32?
      @opened = false
      @closed = false
      @once = false
      @failure : IO::Error? = nil

      # Call before each request. With `once`, the stdlib may not resend it on any
      # Crystal version.
      def start_request(once : Bool = false) : Nil
        @unsent = @opened = @closed = false
        @once = once
        @failure = nil
      end

      def exec(request : HTTP::Request)
        super
      rescue ex
        raise translate(ex)
      end

      # Exceptions raised by the caller's block are never translated.
      def exec(request : HTTP::Request, &)
        from_block = false
        begin
          super(request) do |response|
            begin
              yield response
            rescue ex
              from_block = true
              raise ex
            end
          end
        rescue ex
          raise from_block ? ex : translate(ex)
        end
      end

      def close
        @closed = true
        super
      end

      # Used by the non-block `exec`. Reads the body here, instead of in the stdlib, to
      # apply `max_response_size`. The options differ between Crystal versions.
      private def exec_internal_single(request, **options)
        exec_internal_single(request, **options) do |response|
          return unless response
          if limit = @max_response_size
            return LimitedBody.consume(response, limit)
          end
          response.consume_body_io
          return response
        end
        nil
      rescue ex : IO::Error
        {% unless LIMIT_RESEND %}
          # 1.7 to 1.20 resend after swallowing the error, so keep it to raise from `io`.
          @failure = ex
        {% end %}
        raise ex
      end

      # Opens the socket when there is none, before `HTTP::Client` would. Does nothing
      # here, so the stdlib connects to the target; `ProxiedClient` overrides it.
      private def connect : Nil
      end

      private def translate(ex : Exception) : Exception
        ex.class == Exception && ex.message == EOF_MESSAGE ? IO::EOFError.new(EOF_MESSAGE) : ex
      end

      # `HTTP::Client` calls this for the socket, connecting first when it has none.
      # A failure after the socket was handed out (such as a reconnect by the stdlib)
      # may follow a send, so it does not count as unsent.
      private def io
        # Closed since it was handed out: the stdlib is about to resend.
        if @opened && @closed && (LIMIT_RESEND || @once)
          raise @failure || IO::EOFError.new(EOF_MESSAGE)
        end
        connect if @io.nil?
        socket = super
        @opened = true
        socket
      rescue ex
        @unsent = !@opened
        raise ex
      end
    end

    # What one call to `perform_request` carries from attempt to attempt.
    class Delivery
      # May be sent again after it has left: an idempotent method, not opted out.
      getter? replayable : Bool
      # Opted out of retries, so it must not be resent once sent.
      getter? once : Bool
      # The last attempt failed before the request was sent.
      property? unsent = false
      # The one resend after a stale pooled connection has been used.
      property? replayed = false

      def initialize(@replayable : Bool, @once : Bool = false)
      end
    end
  end
end
