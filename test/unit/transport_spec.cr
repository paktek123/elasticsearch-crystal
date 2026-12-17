require "spec"
require "http/server"
require "../../src/elasticsearch/api"

alias TransportClient = Elasticsearch::API::Common::Client

# Runs a local HTTP server that records the method, request target and body of
# the last request, so specs can check the URL a real action produces.
module TransportSpecHelper
  LAST = [] of Tuple(String, String, String)

  def self.with_server(&)
    server = HTTP::Server.new do |ctx|
      LAST.clear
      LAST << {ctx.request.method, ctx.request.resource, ctx.request.body.try(&.gets_to_end) || ""}
      ctx.response.content_type = "application/json"
      ctx.response.print "{}" unless ctx.request.method == "HEAD"
    end
    address = server.bind_tcp "127.0.0.1", 0
    spawn { server.listen }
    Fiber.yield
    begin
      yield Elasticsearch::API::Client.new({:host => "127.0.0.1", :port => address.port})
    ensure
      server.close
    end
  end
end

describe "Elasticsearch::API::Common::Client request building" do
  describe ".build_query" do
    it "returns an empty string for empty params" do
      TransportClient.build_query({} of String => String).should eq ""
    end

    it "encodes true as true and false as false" do
      params = {:pretty => true, :refresh => false}
      TransportClient.build_query(params).should eq "pretty=true&refresh=false"
    end

    it "url-encodes values" do
      TransportClient.build_query({"q" => "a b&c"}).should eq "q=a+b%26c"
    end

    it "keeps nil as an empty value (existing behaviour)" do
      TransportClient.build_query({"q" => nil}).should eq "q="
    end

    it "stringifies numbers and mixed value types" do
      params = {:size => 10, :q => "x"} of Symbol => (Int32 | String)
      TransportClient.build_query(params).should eq "size=10&q=x"
    end
  end

  describe ".build_url" do
    # The query string is built independent of the HTTP method.
    ["GET", "POST", "PUT", "HEAD", "DELETE"].each do |method|
      it "appends the query string for #{method}" do
        path = "idx/_doc/1?via=#{method}".split('?').first
        TransportClient.build_url(path, {:refresh => false, :via => method}).should eq "idx/_doc/1?refresh=false&via=#{method}"
      end
    end

    it "adds no trailing ? when params are empty" do
      TransportClient.build_url("_cluster/health", {} of String => String).should eq "_cluster/health"
    end
  end

  describe ".parse_response" do
    it "does not raise when Content-Type is missing" do
      res = TransportClient.parse_response(HTTP::Client::Response.new(200, body: "pong"))
      res.should be_a(Elasticsearch::API::Common::Response)
      res.body.should eq "pong"
    end

    it "parses JSON when Content-Type is application/json" do
      headers = HTTP::Headers{"Content-Type" => "application/json; charset=UTF-8"}
      res = TransportClient.parse_response(HTTP::Client::Response.new(200, body: %({"a":1}), headers: headers))
      res.should be_a(Elasticsearch::API::Common::JsonResponse)
      res.status.should eq 200
    end

    it "returns a plain response for HEAD even with JSON content type" do
      headers = HTTP::Headers{"Content-Type" => "application/json"}
      res = TransportClient.parse_response(HTTP::Client::Response.new(404, body: "", headers: headers), "HEAD")
      res.should be_a(Elasticsearch::API::Common::Response)
      res.status.should eq 404
    end
  end

  describe "requests made through real actions" do
    it "index sends only query params, never path parts or the body, on PUT" do
      TransportSpecHelper.with_server do |client|
        client.index({:index => "i", :type => "_doc", :id => "1", :body => {"title" => "secret"}, :refresh => false, :ignore => 404})
        method, target, body = TransportSpecHelper::LAST.first
        method.should eq "PUT"
        target.should eq "/i/_doc/1?refresh=false"
        body.should eq %({"title":"secret"})
        %w(index= type= id= body= ignore= secret).each { |s| target.should_not contain(s) }
      end
    end

    it "indices.forcemerge sends only its own params on POST" do
      TransportSpecHelper.with_server do |client|
        client.indices.forcemerge({:index => "i", :max_num_segments => 1})
        method, target, _ = TransportSpecHelper::LAST.first
        method.should eq "POST"
        target.should eq "/i/_forcemerge?max_num_segments=1"
      end
    end

    it "snapshot.create sends wait_for_completion=false explicitly on PUT" do
      TransportSpecHelper.with_server do |client|
        client.snapshot.create({:repository => "r", :snapshot => "s", :wait_for_completion => false})
        method, target, _ = TransportSpecHelper::LAST.first
        method.should eq "PUT"
        target.should eq "/_snapshot/r/s?wait_for_completion=false"
      end
    end

    it "cluster.health and indices.close send booleans as true/false" do
      TransportSpecHelper.with_server do |client|
        client.cluster.health({:wait_for_no_relocating_shards => false})
        TransportSpecHelper::LAST.first[1].should eq "/_cluster/health?wait_for_no_relocating_shards=false"
        client.indices.close({:index => "i", :ignore_unavailable => true})
        TransportSpecHelper::LAST.first[1].should eq "/i/_close?ignore_unavailable=true"
      end
    end

    it "exists sends no path parts as query params on HEAD" do
      TransportSpecHelper.with_server do |client|
        client.exists({:index => "i", :type => "_doc", :id => "1", :routing => "r"})
        method, target, _ = TransportSpecHelper::LAST.first
        method.should eq "HEAD"
        target.should eq "/i/_doc/1?routing=r"
      end
    end

    it "get still sends its query params on GET" do
      TransportSpecHelper.with_server do |client|
        client.get({:index => "i", :type => "_doc", :id => "1", :version => 3})
        method, target, _ = TransportSpecHelper::LAST.first
        method.should eq "GET"
        target.should eq "/i/_doc/1?version=3"
      end
    end

    it "search keeps its query params and sends the body, not the path parts" do
      TransportSpecHelper.with_server do |client|
        client.search({:index => "i", :size => 5, :body => {"query" => {"match_all" => {} of String => String}}})
        method, target, body = TransportSpecHelper::LAST.first
        method.should eq "GET"
        target.should eq "/i/_search?size=5"
        body.should eq %({"query":{"match_all":{}}})
      end
    end
  end
end
