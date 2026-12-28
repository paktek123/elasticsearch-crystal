require "../spec_helper_base"
require "./support/recording_server"

# Runs against a local TCP server (support/recording_server.cr), no Elasticsearch needed.
private class Received
  property headers = HTTP::Headers.new
  property body = Bytes.empty

  def text : String
    return String.new(body) unless headers["Content-Encoding"]? == "gzip"
    Compress::Gzip::Reader.open(IO::Memory.new(body), &.gets_to_end)
  end
end

private def with_server(settings = {:compression => true}, status = 200, &)
  received = Received.new
  record = ->(headers : HTTP::Headers, body : Bytes) do
    received.headers = headers
    received.body = body
    nil
  end
  RecordingServer.open(record, status) do |port|
    client = Elasticsearch::Test::Client.new({:host => "127.0.0.1", :port => port}.merge(settings))
    begin
      yield client, received
    ensure
      client.close
    end
  end
end

private BULK_BODY  = [{"index" => {"_id" => "1"}}, {"title" => "héllo"}]
private NDJSON     = %({"index":{"_id":"1"}}\n{"title":"héllo"}\n)
private REPETITIVE = NDJSON * 200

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

  it "compresses at :compression_level, also through namespaces and with_options" do
    sizes = {} of Int32 => Int32
    [0, 1, 9, "9"].each do |level|
      with_server({:compression => true, :compression_level => level}) do |client, received|
        {client, client.with_options(opaque_id: "child")}.each do |c|
          c.perform_request("POST", "_bulk", body: REPETITIVE)
          received.text.should eq(REPETITIVE)
          c.indices.create({:index => "test", :body => REPETITIVE})
          received.text.should eq(REPETITIVE)
        end
        sizes[level.to_i] = received.body.size
      end
    end
    sizes[0].should be > REPETITIVE.bytesize
    sizes[9].should be < sizes[0]
  end

  it "keeps the default level when :compression_level is unset" do
    expected = IO::Memory.new
    Compress::Gzip::Writer.open(expected, &.print(REPETITIVE))
    with_server do |client, received|
      client.perform_request("POST", "_bulk", body: REPETITIVE)
      # The first 10 bytes are the gzip header, which holds a timestamp
      received.body[10..].should eq(expected.to_slice[10..])
    end
  end

  it "uses :compression_level with :server_mode => :serverless" do
    with_server({:server_mode => :serverless, :compression_level => 0}) do |client, received|
      client.perform_request("POST", "_bulk", body: REPETITIVE)
      received.headers["Content-Encoding"].should eq("gzip")
      received.body.size.should be > REPETITIVE.bytesize
      received.text.should eq(REPETITIVE)
    end
  end

  it "does not turn compression on with :compression_level alone" do
    with_server({:compression_level => 9}) do |client, received|
      client.perform_request("POST", "_bulk", body: REPETITIVE)
      received.headers["Content-Encoding"]?.should be_nil
      String.new(received.body).should eq(REPETITIVE)
    end
  end

  it "rejects other :compression_level values when the client is built" do
    [-1, 10, 1.0, true, false, "10", "-1", "1.5", "fast", "", nil].each do |value|
      expect_raises(ArgumentError, ":compression_level") do
        Elasticsearch::Test::Client.new({:compression_level => value})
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
