require "spec"
require "socket"
require "../../src/elasticsearch/api"

# The first byte the client writes on a new connection, or nil if it never connects.
# A TLS connection starts with a handshake record (0x16), plain HTTP with the method name.
private def first_byte_sent(method : String, settings) : UInt8?
  server = TCPServer.new("127.0.0.1", 0)
  seen = Channel(UInt8?).new(16)
  spawn do
    while socket = server.accept?
      seen.send(socket.read_byte)
      socket.close
    end
  end

  client = Elasticsearch::API::Client.new(settings.merge({:host => "127.0.0.1", :port => server.local_address.port}))
  spawn do
    # the request fails: the server does not complete the handshake
    client.perform_request(method, "idx", {} of String => String, {"a" => "b"})
  rescue IO::Error | OpenSSL::Error | Elasticsearch::ConnectionError
  end

  select
  when byte = seen.receive
    byte
  when timeout(10.seconds)
    nil
  end
ensure
  server.try &.close
end

describe "TLS transport" do
  %w(GET POST PUT DELETE HEAD).each do |method|
    it "uses TLS for #{method} when the client has credentials and no :scheme" do
      first_byte_sent(method, {:api_key => "dummy"}).should eq 0x16_u8
    end

    it "uses TLS for #{method} with :scheme => \"https\"" do
      first_byte_sent(method, {:scheme => "https"}).should eq 0x16_u8
    end
  end
end
