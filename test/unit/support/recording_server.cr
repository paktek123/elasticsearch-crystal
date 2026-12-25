require "compress/gzip"
require "http"
require "socket"

# A local server for specs that check what was sent on the wire. Not HTTP::Server: before
# Crystal 1.22 it gunzips request bodies and drops their Content-Encoding header.
module RecordingServer
  # Yields the port of a server that passes each request's headers and raw body to
  # `on_request` and answers with `status` and a gzipped `{"errors":false}`.
  def self.open(on_request : HTTP::Headers, Bytes -> Nil, status : Int32 = 200, &)
    server = TCPServer.new("127.0.0.1", 0)
    spawn do
      while socket = server.accept?
        spawn serve(socket, on_request, status)
      end
    end
    begin
      yield server.local_address.port
    ensure
      server.close
    end
  end

  private def self.serve(socket : TCPSocket, on_request : HTTP::Headers, Bytes -> Nil, status : Int32)
    while request_line = socket.gets
      HTTP.parse_headers_and_body(socket, decompress: false) do |headers, body|
        io = IO::Memory.new
        IO.copy(body, io) if body
        on_request.call(headers, io.to_slice)
      end
      payload = IO::Memory.new
      Compress::Gzip::Writer.open(payload, &.print(%({"errors":false})))
      socket << "HTTP/1.1 " << status << " Status\r\nContent-Type: application/json\r\n"
      socket << "Content-Encoding: gzip\r\nContent-Length: " << payload.bytesize << "\r\n\r\n"
      socket.write(payload.to_slice) unless request_line.starts_with?("HEAD ")
      socket.flush
    end
  rescue IO::Error
    # The client closed the connection
  ensure
    socket.close
  end
end
