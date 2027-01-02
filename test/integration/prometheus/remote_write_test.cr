require "../../spec_helper"

# A protobuf field: varint (wire type 0), 64-bit (1) or length-delimited (2).
private def field(io : IO, number : Int32, value)
  case value
  in Int64
    varint(io, (number << 3).to_u64)
    varint(io, value.to_u64)
  in Float64
    varint(io, (number << 3 | 1).to_u64)
    io.write_bytes(value, IO::ByteFormat::LittleEndian)
  in Bytes
    varint(io, (number << 3 | 2).to_u64)
    varint(io, value.size.to_u64)
    io.write(value)
  end
end

private def varint(io : IO, value : UInt64)
  while value >= 0x80
    io.write_byte((value & 0x7f | 0x80).to_u8)
    value >>= 7
  end
  io.write_byte(value.to_u8)
end

private def message(&) : Bytes
  io = IO::Memory.new
  yield io
  io.to_slice
end

# An uncompressed `prometheus.WriteRequest` with one sample: WriteRequest.timeseries (1),
# TimeSeries.labels (1) and samples (2), Label.name (1) and value (2), Sample.value (1) and
# timestamp (2, milliseconds).
private def write_request(labels : Hash(String, String), value : Float64, time : Time) : Bytes
  series = message do |io|
    labels.each do |name, text|
      field(io, 1, message { |label| field(label, 1, name.to_slice); field(label, 2, text.to_slice) })
    end
    field(io, 2, message { |sample| field(sample, 1, value); field(sample, 2, time.to_unix_ms) })
  end
  message { |io| field(io, 1, series) }
end

# Needs Elasticsearch >= 9.4; skipped on older servers, where the endpoint does not exist.
describe "Prometheus remote write (integration)" do
  client = Elasticsearch::Test.client

  it "writes a sample that a query then returns" do
    skip_unless_es(">= 9.4")
    stream = "metrics-crystal.prometheus-default"
    # wipe_cluster leaves data streams behind
    cleanup = -> { client.perform_request("DELETE", "_data_stream/#{stream}", {"ignore" => "404"}) }
    cleanup.call
    # with :compression the payload must still arrive as it is
    compressing = Elasticsearch::Test::Client.new(Elasticsearch::Test.settings.merge({:compression => true}))
    begin
      now = Time.utc
      payload = write_request({"__name__" => "crystal_remote_write", "host" => "a"}, 0.5, now)
      compressing.prometheus.remote_write({:body => payload, :dataset => "crystal"}).should eq ""
      client.indices.refresh({:index => stream})

      query = {:query => "crystal_remote_write", :time => (now + 1.second).to_rfc3339, :index => stream}
      result = client.prometheus.query(query).as(JSON::Any)
      result["data"]["result"][0]["value"][1].as_s.to_f.should eq 0.5
    ensure
      compressing.close
      cleanup.call
    end
  end
end
