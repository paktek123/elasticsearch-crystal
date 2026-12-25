require "compress/gzip"
require "openssl"
require "../errors"

module Elasticsearch
  module Transport
    # The `body_io` of a streamed response. It remembers whether the body was read
    # to the end, and raises socket failures as Elasticsearch errors.
    class StreamBody < IO
      getter? closed = false
      # True once the connection failed while the body was being read.
      getter? failed = false
      @eof = false

      def initialize(@source : IO)
      end

      def read(slice : Bytes) : Int32
        check_open
        return 0 if slice.empty?
        count = guard { @source.read(slice) }.to_i32
        finish if count == 0
        count
      end

      def peek : Bytes?
        check_open
        bytes = guard { @source.peek }
        finish if bytes && bytes.empty?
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

      # The source has nothing more to give. With a `Content-Length` that can also
      # mean the connection closed early, which is an error and not the end.
      private def finish : Nil
        source = @source
        if source.is_a?(IO::Sized) && source.read_remaining > 0
          @failed = true
          raise Elasticsearch::ConnectionError.new("Connection closed with #{source.read_remaining} bytes of the response body unread")
        end
        @eof = true
      end

      private def guard(&)
        yield
      rescue e : IO::TimeoutError
        @failed = true
        raise Elasticsearch::ConnectionTimeout.new(e.message, e)
      rescue e : IO::Error | OpenSSL::SSL::Error | Compress::Deflate::Error | Compress::Gzip::Error
        @failed = true
        raise Elasticsearch::ConnectionError.new(e.message, e)
      end
    end
  end
end
