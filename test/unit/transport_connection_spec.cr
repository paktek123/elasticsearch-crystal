require "../spec_helper_base"
require "http/server"

# What only old Crystal versions do, triggered by hand. No Elasticsearch needed.

private EOF_MESSAGE = Elasticsearch::Transport::Connection::EOF_MESSAGE

private class Probe < Elasticsearch::Transport::Connection
  # What the stdlib does to resend: connect, close, connect again.
  def resend : Nil
    io
    close
    io
  end
end

private def failing_connection(message : String)
  connection = Elasticsearch::Transport::Connection.new("127.0.0.1", 9)
  connection.before_request { raise Exception.new(message) }
  connection
end

private def with_server(&)
  server = HTTP::Server.new { |ctx| ctx.response.print "ok" }
  port = server.bind_tcp("127.0.0.1", 0).port
  spawn { server.listen }
  Fiber.yield
  begin
    yield port
  ensure
    server.close
  end
end

describe Elasticsearch::Transport::Connection do
  it "raises the bare end of response exception of Crystal 1.0 as IO::EOFError" do
    expect_raises(IO::EOFError, EOF_MESSAGE) { failing_connection(EOF_MESSAGE).exec("GET", "/") }
    expect_raises(IO::EOFError, EOF_MESSAGE) { failing_connection(EOF_MESSAGE).exec("GET", "/") { } }
  end

  it "leaves other exceptions alone" do
    error = expect_raises(Exception, "other") { failing_connection("other").exec("GET", "/") }
    error.class.should eq(Exception)
  end

  it "never translates an exception of the caller's block" do
    with_server do |port|
      connection = Elasticsearch::Transport::Connection.new("127.0.0.1", port)
      error = expect_raises(Exception, EOF_MESSAGE) do
        connection.exec("GET", "/") { raise Exception.new(EOF_MESSAGE) }
      end
      error.class.should eq(Exception)
      connection.close
    end
  end

  it "refuses a resend by the stdlib, leaving it to the pool" do
    with_server do |port|
      # {once, reused}
      [{true, true}, {true, false}, {false, true}, {false, false}].each do |(once, reused)|
        probe = Probe.new("127.0.0.1", port)
        probe.get("/") if reused
        probe.start_request(once)
        # 1.7 to 1.20 are only stopped from resending what must be sent once
        if Elasticsearch::Transport::Connection::LIMIT_RESEND || once
          expect_raises(IO::EOFError, EOF_MESSAGE) { probe.resend }
        else
          probe.resend
        end
        probe.close
      end
    end
  end
end
