require "http/server"
require "../spec_helper_base"

# perform_request must send exactly one HTTP request per call, and the body it
# returns must come from that request. No Elasticsearch needed.
describe "perform_request sends one request per call" do
  it "sends a single GET and returns its parsed body" do
    hits = 0
    server = HTTP::Server.new do |ctx|
      hits += 1
      ctx.request.body.try &.gets_to_end
      ctx.response.content_type = "application/json"
      ctx.response.print %({"count":3})
    end
    address = server.bind_tcp "127.0.0.1", 0
    spawn { server.listen }
    Fiber.yield
    begin
      client = Elasticsearch::API::Client.new({:host => "127.0.0.1", :port => address.port})
      client.count({:index => "i"}).as(JSON::Any)["count"].as_i.should eq 3
      hits.should eq 1
    ensure
      server.close
    end
  end
end
