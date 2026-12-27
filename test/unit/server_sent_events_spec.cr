require "spec"
require "../../src/elasticsearch/helpers/server_sent_events"

# Hands out at most `size` bytes per read, so lines and characters arrive in pieces.
private class TrickleIO < IO
  def initialize(text : String, @size : Int32)
    @io = IO::Memory.new(text)
  end

  def read(slice : Bytes) : Int32
    @io.read(slice[0, Math.min(@size, slice.size)])
  end

  def write(slice : Bytes) : NoReturn
    raise IO::Error.new("read only")
  end
end

private def events(io : IO)
  result = [] of {String, String}
  Elasticsearch::Helpers::ServerSentEvents.each(io) { |data, type| result << {data.to_json, type} }
  result
end

private def events(text : String)
  events(IO::Memory.new(text))
end

describe Elasticsearch::Helpers::ServerSentEvents do
  # The framing Elasticsearch uses, with a byte order mark before every event
  stream = "\uFEFFevent: message\ndata: {\"delta\":\"héllo\"}\n\n" \
           "\uFEFFevent: message\ndata: {\"delta\":\"☃\"}\n\n" \
           "\uFEFFevent: message\ndata: [DONE]\n\n"

  it "yields each payload, whatever the size of the reads" do
    expected = [{ %({"delta":"héllo"}), "message" }, { %({"delta":"☃"}), "message" }]
    events(stream).should eq expected
    {1, 2, 7}.each { |size| events(TrickleIO.new(stream, size)).should eq expected }
  end

  it "joins multiple data lines and skips comments and unknown fields" do
    text = ": keep-alive\r\n\r\nid: 1\r\nretry: 5\r\ndata: {\"a\":\r\n: comment\r\ndata:1}\r\n\r\n"
    events(text).should eq [{ %({"a":1}), "message" }]
  end

  it "resets the event type after each block" do
    text = "event: error\ndata: 1\n\ndata: 2\n\nevent: ping\n\ndata: 3\n\n"
    events(text).should eq [{"1", "error"}, {"2", "message"}, {"3", "message"}]
  end

  it "yields the last event when the stream ends without a blank line" do
    events("data: 1\n\ndata: 2").should eq [{"1", "message"}, {"2", "message"}]
    events("").should be_empty
  end

  it "ignores what follows [DONE], but reads it" do
    io = IO::Memory.new("data: 1\n\ndata: [DONE]\n\ndata: 2\n\n")
    events(io).should eq [{"1", "message"}]
    io.pos.should eq io.size
  end

  it "raises on a payload that is not JSON" do
    expect_raises(JSON::ParseException) { events("data: nope\n\n") }
  end
end
