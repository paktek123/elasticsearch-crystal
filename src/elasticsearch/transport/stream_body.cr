require "openssl"
require "../errors"

module Elasticsearch
  module Transport
    # The `body_io` of a streamed response. It remembers whether the body was read
    # to the end, and raises socket failures as Elasticsearch errors.
    class StreamBody < IO
      getter? closed = false
      @eof = false

      def initialize(@source : IO)
      end

      def read(slice : Bytes) : Int32
        check_open
        return 0 if slice.empty?
        count = guard { @source.read(slice) }.to_i32
        @eof = true if count == 0
        count
      end

      def peek : Bytes?
        check_open
        bytes = guard { @source.peek }
        @eof = true if bytes && bytes.empty?
        bytes
      end

      def write(slice : Bytes) : NoReturn
        raise IO::Error.new("Can't write to a response body")
      end

      def close : Nil
        @closed = true
      end

      # True when nothing of the body is left on the connection. Never reads, so it
      # can't block on a stream the caller stopped consuming.
      def consumed? : Bool
        source = @source
        @eof || (source.is_a?(IO::Sized) && source.read_remaining == 0)
      end

      private def guard(&)
        yield
      rescue e : IO::TimeoutError
        raise Elasticsearch::ConnectionTimeout.new(e.message, e)
      rescue e : IO::Error | OpenSSL::SSL::Error
        raise Elasticsearch::ConnectionError.new(e.message, e)
      end
    end
  end
end
