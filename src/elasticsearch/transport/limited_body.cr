require "http/client"
require "mime/media_type"
require "../errors"

module Elasticsearch
  module Transport
    # Reads from `source` and raises `ResponseTooLargeError` once more than `limit`
    # bytes have been read. The bytes are counted as they come out of `source`, so
    # after decompression when that is a decompressing IO.
    class LimitedBody < IO
      @count = 0_i64

      def initialize(@source : IO, @limit : Int32)
      end

      # The whole of `source` as a String. A nil `limit` means no limit.
      def self.read_all(source : IO, limit : Int32?) : String
        (limit ? new(source, limit) : source).gets_to_end
      end

      # Reads `source` to the end without keeping it.
      def self.skip_all(source : IO, limit : Int32?) : Nil
        (limit ? new(source, limit) : source).skip_to_end
      end

      # A copy of `response`, whose body has not been read yet, with the body read.
      def self.consume(response : HTTP::Client::Response, limit : Int32) : HTTP::Client::Response
        return response unless source = response.body_io?
        body = new(source, limit)
        # The stdlib sets the encoding on `source`, where only its own readers see it
        content_type = response.headers["Content-Type"]?
        charset = content_type.try { |value| MIME::MediaType.parse?(value) }.try(&.["charset"]?)
        body.set_encoding(charset, invalid: :skip) if charset && charset != "utf-8"
        HTTP::Client::Response.new(response.status, body.gets_to_end, response.headers,
          response.status_message, response.version)
      end

      # Starts counting from zero again.
      def reset : Nil
        @count = 0_i64
      end

      def read(slice : Bytes) : Int32
        count = @source.read(slice).to_i32
        @count += count
        raise Elasticsearch::ResponseTooLargeError.new(@limit) if @count > @limit
        count
      end

      def peek : Bytes?
        @source.peek
      end

      def write(slice : Bytes) : NoReturn
        raise IO::Error.new("Can't write to a response body")
      end
    end
  end
end
