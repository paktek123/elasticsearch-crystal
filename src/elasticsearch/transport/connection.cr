require "http/client"

module Elasticsearch
  module Transport
    # An `HTTP::Client` that knows whether a failed request was ever sent, and that
    # behaves on old Crystal versions as on new ones when a server hangs up.
    class Connection < HTTP::Client
      # The message of the bare `Exception` that Crystal 1.0 and 1.1 raise when the
      # server closes the connection without answering. Newer ones raise `IO::EOFError`.
      EOF_MESSAGE = "Unexpected end of http response"

      # Up to 1.6 the stdlib resends any request once when the response is empty, a sent
      # POST included, which 1.21+ no longer does. 1.7 to 1.20 also resend after an
      # `IO::Error`; refusing that resend would hide the error, so they are left alone.
      LIMIT_RESEND = {{ compare_versions(Crystal::VERSION, "1.7.0") < 0 || compare_versions(Crystal::VERSION, "1.21.0") >= 0 }}

      # True when the last request failed because no connection could be opened.
      getter? unsent = false
      @opened = false
      @closed = false
      @resendable = false

      # Call before each request. Only an idempotent request on a reused connection
      # may be resent by the stdlib.
      def start_request(idempotent : Bool) : Nil
        @unsent = @opened = @closed = false
        @resendable = idempotent && !@io.nil?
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

      private def translate(ex : Exception) : Exception
        ex.class == Exception && ex.message == EOF_MESSAGE ? IO::EOFError.new(EOF_MESSAGE) : ex
      end

      # `HTTP::Client` calls this for the socket, connecting first when it has none.
      # A failure after the socket was handed out (such as a reconnect by the stdlib)
      # may follow a send, so it does not count as unsent.
      private def io
        # Closed since it was handed out: the stdlib is about to resend.
        raise IO::EOFError.new(EOF_MESSAGE) if LIMIT_RESEND && @opened && @closed && !@resendable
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
      # The last attempt failed before the request was sent.
      property? unsent = false
      # The one resend after a stale pooled connection has been used.
      property? replayed = false
    end
  end
end
