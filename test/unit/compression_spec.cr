require "../spec_helper_base"
require "compress/gzip"
require "http"
require "socket"

# Runs against a local TCP server, no Elasticsearch needed. Not HTTP::Server: before
# Crystal 1.22 it gunzips request bodies and drops their Content-Encoding header.
private class Received
  property headers = HTTP::Headers.new
  property body = Bytes.empty

  def text : String
    return String.new(body) unless headers["Content-Encoding"]? == "gzip"
    Compress::Gzip::Reader.open(IO::Memory.new(body), &.gets_to_end)
  end
end

private def serve(socket : TCPSocket, received : Received, status : Int32)
  while socket.gets # request line
    HTTP.parse_headers_and_body(socket, decompress: false) do |headers, body|
      received.headers = headers
      io = IO::Memory.new
      IO.copy(body, io) if body
      received.body = io.to_slice
    end
    payload = IO::Memory.new
    Compress::Gzip::Writer.open(payload, &.print(%({"errors":false})))
    socket << "HTTP/1.1 " << status << " Status\r\nContent-Type: application/json\r\n"
    socket << "Content-Encoding: gzip\r\nContent-Length: " << payload.bytesize << "\r\n\r\n"
    socket.write(payload.to_slice)
    socket.flush
  end
rescue IO::Error
  # The client closed the connection
ensure
  socket.close
end

private def with_server(settings = {:compression => true}, status = 200, &)
  received = Received.new
  server = TCPServer.new("127.0.0.1", 0)
  spawn do
    while socket = server.accept?
      spawn serve(socket, received, status)
    end
  end
  client = Elasticsearch::Test::Client.new({:host => "127.0.0.1", :port => server.local_address.port}.merge(settings))
  begin
    yield client, received
  ensure
    client.close
    server.close
  end
end

private BULK_BODY = [{"index" => {"_id" => "1"}}, {"title" => "héllo"}]
private NDJSON    = %({"index":{"_id":"1"}}\n{"title":"héllo"}\n)

describe "Compression" do
  it "gzips a JSON request body and asks for gzip responses" do
    with_server do |client, received|
      client.perform_request("POST", "test/_search", body: {"size" => 1})
      received.headers["Content-Encoding"].should eq("gzip")
      received.headers["Accept-Encoding"].should contain("gzip")
      received.headers["Content-Length"].should eq(received.body.size.to_s)
      received.text.should eq(%({"size":1}))
    end
  end

  it "gzips bulk NDJSON, also through with_options" do
    with_server do |client, received|
      {client, client.with_options(opaque_id: "child")}.each do |c|
        c.bulk({:index => "test", :body => BULK_BODY})
        received.headers["Content-Encoding"].should eq("gzip")
        received.headers["Content-Type"].should eq("application/x-ndjson")
        received.text.should eq(NDJSON)
      end
    end
  end

  it "does not compress by default" do
    with_server({} of Symbol => Bool) do |client, received|
      client.bulk({:index => "test", :body => BULK_BODY})
      received.headers["Content-Encoding"]?.should be_nil
      String.new(received.body).should eq(NDJSON)
    end
  end

  it "accepts true and false as strings" do
    with_server({:compression => "true"}) do |client, received|
      client.perform_request("POST", "_search", body: {"size" => 1})
      received.headers["Content-Encoding"].should eq("gzip")
    end
    with_server({:compression => "false"}) do |client, received|
      client.perform_request("POST", "_search", body: {"size" => 1})
      received.headers["Content-Encoding"]?.should be_nil
    end
  end

  it "rejects other :compression values" do
    [1, "True", "yes", "gzip"].each do |value|
      with_server({:compression => value}) do |client, _|
        expect_raises(ArgumentError, ":compression") { client.perform_request("GET", "_search") }
      end
    end
  end

  it "sends no Content-Encoding without a body" do
    with_server do |client, received|
      client.perform_request("GET", "_cluster/health")
      received.headers["Content-Encoding"]?.should be_nil
      received.body.should be_empty
    end
  end

  it "leaves a body with its own Content-Encoding alone" do
    with_server do |client, received|
      client.perform_request("POST", "_search", body: {"size" => 1}, headers: {"Content-Encoding" => "identity"})
      received.headers["Content-Encoding"].should eq("identity")
      String.new(received.body).should eq(%({"size":1}))
    end
  end

  it "parses gzip responses, with compression on or off" do
    [{:compression => true}, {:compression => false}].each do |settings|
      with_server(settings) do |client, _|
        client.perform_request("GET", "_search")["errors"].as_bool.should be_false
      end
    end
  end

  it "decompresses error and streamed responses" do
    with_server(status: 400) do |client, _|
      error = expect_raises(Elasticsearch::BadRequestError) { client.perform_request("GET", "_search") }
      error.body.to_s.should contain("errors")
    end
    with_server do |client, _|
      client.perform_request("GET", "_search") { |response| response.body_io.gets_to_end }.should eq(%({"errors":false}))
    end
  end
end
