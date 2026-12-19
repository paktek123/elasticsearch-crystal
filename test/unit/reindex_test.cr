require "http/server"
require "../spec_helper_base"

# Unit specs: a local HTTP::Server records the request line and headers. No Elasticsearch needed.
module ReindexTestHelper
  LAST = [] of {String, String, String?}

  def self.with_server(&)
    server = HTTP::Server.new do |ctx|
      LAST.clear
      ctx.request.body.try &.gets_to_end # drain, so the connection can be reused
      LAST << {ctx.request.method, ctx.request.resource, ctx.request.headers["Content-Type"]?}
      ctx.response.content_type = "application/json"
      ctx.response.print "{}"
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

describe "Reindex and rethrottle requests" do
  it "sends query params and a JSON Content-Type on POST _reindex" do
    ReindexTestHelper.with_server do |client|
      client.reindex({:wait_for_completion => "false", :refresh => "true", :body => {"source" => {"index" => "a"}, "dest" => {"index" => "b"}}})
      method, resource, content_type = ReindexTestHelper::LAST.first
      method.should eq "POST"
      resource.should eq "/_reindex?wait_for_completion=false&refresh=true"
      content_type.should eq "application/json"
    end
  end

  it "sends requests_per_second on every rethrottle API" do
    ReindexTestHelper.with_server do |client|
      client.reindex_rethrottle({:task_id => "node:1", :requests_per_second => "-1"})
      ReindexTestHelper::LAST.first[1].should eq "/_reindex/node%3A1/_rethrottle?requests_per_second=-1"
      client.update_by_query_rethrottle({:task_id => "node:1", :requests_per_second => "2"})
      ReindexTestHelper::LAST.first[1].should eq "/_update_by_query/node%3A1/_rethrottle?requests_per_second=2"
      client.delete_by_query_rethrottle({:task_id => "node:1", :requests_per_second => "3"})
      ReindexTestHelper::LAST.first[1].should eq "/_delete_by_query/node%3A1/_rethrottle?requests_per_second=3"
    end
  end

  it "percent-encodes task_id so it cannot add path segments or query params" do
    ReindexTestHelper.with_server do |client|
      client.reindex_rethrottle({:task_id => "x/../../other?foo=bar#f", :requests_per_second => "1"})
      resource = ReindexTestHelper::LAST.first[1]
      resource.should eq "/_reindex/x%2F..%2F..%2Fother%3Ffoo%3Dbar%23f/_rethrottle?requests_per_second=1"
    end
  end

  it "rejects . and .. as a task_id on every rethrottle API" do
    ReindexTestHelper.with_server do |client|
      ReindexTestHelper::LAST.clear
      [".", ".."].each do |id|
        expect_raises(ArgumentError) { client.reindex_rethrottle({:task_id => id, :requests_per_second => "1"}) }
        expect_raises(ArgumentError) { client.update_by_query_rethrottle({:task_id => id, :requests_per_second => "1"}) }
        expect_raises(ArgumentError) { client.delete_by_query_rethrottle({:task_id => id, :requests_per_second => "1"}) }
      end
      ReindexTestHelper::LAST.size.should eq 0
    end
  end

  it "does not leak :body or path arguments into the query string on POST and PUT" do
    ReindexTestHelper.with_server do |client|
      client.indices.put_alias({:index => "test", :name => "test_alias", :body => {"filter" => {"match_all" => {} of String => String}}})
      method, resource, _ = ReindexTestHelper::LAST.first
      method.should eq "PUT"
      resource.should eq "/test/_alias/test_alias"
      client.indices.update_aliases({:body => {"actions" => [] of String}})
      ReindexTestHelper::LAST.first[1].should eq "/_aliases"
    end
  end
end
