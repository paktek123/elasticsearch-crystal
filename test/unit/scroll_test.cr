require "../spec_helper_base"
require "http/server"

# Unit specs that need no Elasticsearch: a local HTTP::Server records what the client sends.
module Elasticsearch
  module Test
    class WireRequest
      property method = "", resource = "", body = "", content_type = ""
    end

    def self.with_recording_server(&)
      recorded = WireRequest.new
      server = HTTP::Server.new do |context|
        recorded.method = context.request.method
        recorded.resource = context.request.resource
        recorded.body = context.request.body.try(&.gets_to_end) || ""
        recorded.content_type = context.request.headers["Content-Type"]? || ""
        context.response.content_type = "application/json"
        context.response.print %({"acknowledged":true})
      end
      address = server.bind_tcp "127.0.0.1", 0
      spawn { server.listen }
      Fiber.yield
      begin
        yield Elasticsearch::Test::Client.new({:host => "127.0.0.1", :port => address.port}), recorded
      ensure
        server.close
      end
    end

    describe "Scroll API (request shape)" do
      it "scroll sends POST /_search/scroll with scroll_id and scroll in the body" do
        with_recording_server do |client, req|
          client.scroll({:scroll_id => "abc123==", :scroll => "1m"})
          req.method.should eq "POST"
          req.resource.should eq "/_search/scroll"
          req.content_type.should eq "application/json"
          JSON.parse(req.body).as_h.should eq({"scroll_id" => JSON::Any.new("abc123=="), "scroll" => JSON::Any.new("1m")})
        end
      end

      it "scroll forwards rest_total_hits_as_int as a query param, not in the body" do
        with_recording_server do |client, req|
          client.scroll({:scroll_id => "abc", :scroll => "1m", :rest_total_hits_as_int => "true"})
          req.method.should eq "POST"
          req.resource.should eq "/_search/scroll?rest_total_hits_as_int=true"
          JSON.parse(req.body).as_h.keys.should eq ["scroll_id", "scroll"]
        end
      end

      it "scroll does not put a very long scroll_id in the URL" do
        with_recording_server do |client, req|
          long_id = "x" * 20_000
          client.scroll({:scroll_id => long_id})
          req.resource.should eq "/_search/scroll"
          JSON.parse(req.body)["scroll_id"].as_s.should eq long_id
        end
      end

      it "scroll requires scroll_id" do
        with_recording_server do |client, _|
          expect_raises(ArgumentError) { client.scroll({:scroll => "1m"}) }
        end
      end

      it "clear_scroll with a body sends DELETE /_search/scroll with the body" do
        with_recording_server do |client, req|
          client.clear_scroll({:body => {"scroll_id" => ["id1", "id2"]}})
          req.method.should eq "DELETE"
          req.resource.should eq "/_search/scroll"
          JSON.parse(req.body)["scroll_id"].as_a.map(&.as_s).should eq ["id1", "id2"]
        end
      end

      it "clear_scroll with scroll_id _all sends the ID in the body, not the path" do
        with_recording_server do |client, req|
          client.clear_scroll({:scroll_id => "_all"})
          req.method.should eq "DELETE"
          req.resource.should eq "/_search/scroll"
          JSON.parse(req.body)["scroll_id"].as_a.map(&.as_s).should eq ["_all"]
        end
      end

      it "clear_scroll with an Array of scroll IDs sends them in the body" do
        with_recording_server do |client, req|
          client.clear_scroll({:scroll_id => ["a", "b"]})
          req.resource.should eq "/_search/scroll"
          JSON.parse(req.body)["scroll_id"].as_a.map(&.as_s).should eq ["a", "b"]
        end
      end

      it "clear_scroll rejects a non-String, non-Array scroll_id" do
        with_recording_server do |client, _|
          expect_raises(ArgumentError) { client.clear_scroll({:scroll_id => 1}) }
        end
      end

      it "scroll rejects a non-String scroll_id" do
        with_recording_server do |client, _|
          expect_raises(ArgumentError, /scroll_id/) { client.scroll({:scroll_id => 1}) }
        end
      end

      it "clear_scroll requires scroll_id or body" do
        with_recording_server do |client, _|
          expect_raises(ArgumentError) { client.clear_scroll }
        end
      end
    end

    describe "POST query params (regression)" do
      it "update does not put body or path parts in the query string" do
        with_recording_server do |client, req|
          client.update({:index => "idx", :type => "_doc", :id => "1", :body => {"doc" => {"a" => 1}}})
          req.method.should eq "POST"
          req.resource.should_not contain("body")
          req.resource.should_not contain("index=")
          req.resource.should_not contain("id=")
          JSON.parse(req.body)["doc"]["a"].as_i.should eq 1
        end
      end

      it "bulk keeps the payload out of the URL" do
        with_recording_server do |client, req|
          client.bulk({:index => "idx", :refresh => "true", :body => [{"index" => {"_id" => "1"}}, {"a" => 1}]})
          req.method.should eq "POST"
          req.resource.should eq "/idx/_bulk?refresh=true"
          req.body.should_not eq ""
        end
      end
    end

    describe "PUT query params (transport)" do
      it "put_index_template sends create/master_timeout but not name or body in the URL" do
        with_recording_server do |client, req|
          client.indices.put_index_template({:name => "t1", :create => "true", :master_timeout => "5s", :body => {"index_patterns" => ["a-*"]}})
          req.method.should eq "PUT"
          req.resource.should eq "/_index_template/t1?create=true&master_timeout=5s"
          JSON.parse(req.body)["index_patterns"].as_a.map(&.as_s).should eq ["a-*"]
        end
      end

      it "put_index_template without params sends a bare URL" do
        with_recording_server do |client, req|
          client.indices.put_index_template({:name => "my index/x", :body => {"index_patterns" => ["a-*"]}})
          req.resource.should eq "/_index_template/my%20index%2Fx"
        end
      end
    end
  end
end
