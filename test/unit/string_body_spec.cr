require "../spec_helper_base"
require "./support/recording_server"

# Runs against a local TCP server (support/recording_server.cr), no Elasticsearch needed.
describe "A String :body" do
  json = %({"query":{"match_all":{}}})

  it "is sent unchanged on POST, PUT and GET, as a JSON body" do
    bodies = [] of {String, String?}
    record = ->(headers : HTTP::Headers, body : Bytes) do
      bodies << {String.new(body), headers["Content-Type"]?}
      nil
    end
    RecordingServer.open(record) do |port|
      client = Elasticsearch::API::Client.new({:host => "127.0.0.1", :port => port})
      begin
        client.index({:index => "a", :body => json})
        client.indices.create({:index => "a", :body => json})
        client.search({:index => "a", :body => json})
        client.indices.create({:index => "a", :body => {"query" => {"match_all" => {} of String => String}}})
      ensure
        client.close
      end
    end
    bodies.map(&.first).should eq [json] * 4
    bodies.map(&.last).uniq.size.should eq 1
  end

  it "that is empty is not sent on GET" do
    sizes = [] of Int32
    record = ->(headers : HTTP::Headers, body : Bytes) do
      sizes << body.size
      nil
    end
    RecordingServer.open(record) do |port|
      client = Elasticsearch::API::Client.new({:host => "127.0.0.1", :port => port})
      begin
        client.search({:index => "a", :body => ""})
      ensure
        client.close
      end
    end
    sizes.should eq [0]
  end
end
