require "http/client"

module Elasticsearch
  module Transport
    # An `HTTP::Client` that knows whether a failed request was ever sent.
    class Connection < HTTP::Client
      # True when the last request failed because no connection could be opened.
      getter? unsent = false
      @opened = false

      # Call before each request.
      def start_request : Nil
        @unsent = @opened = false
      end

      # `HTTP::Client` calls this for the socket, connecting first when it has none.
      # A failure after the socket was handed out (such as a reconnect by the stdlib)
      # may follow a send, so it does not count as unsent.
      private def io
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
