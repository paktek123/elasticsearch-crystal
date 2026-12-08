require "../../src/elasticsearch/api"
require "spec"

# Client whose transport is stubbed: records requests instead of sending them.
class StubbedClient < Elasticsearch::API::Client
  protected def execute(method : String, endpoint : String, headers : HTTP::Headers, body : String?) : HTTP::Client::Response
    StubbedClient.sink << {method: method, endpoint: endpoint, headers: headers, timeout: @options.request_timeout}
    HTTP::Client::Response.new(200, "{}", HTTP::Headers{"Content-Type" => "application/json"})
  end

  def self.sink
    @@sink ||= [] of NamedTuple(method: String, endpoint: String, headers: HTTP::Headers, timeout: Time::Span?)
  end
end

# Namespace clients are built by Client, so stub their transport the same way.
{% for ns in %w(Cat Cluster Indices Ingest Nodes Snapshot Tasks) %}
class Elasticsearch::API::{{ns.id}}::{{ns.id}}Client
  protected def execute(method : String, endpoint : String, headers : HTTP::Headers, body : String?) : HTTP::Client::Response
    StubbedClient.sink << {method: method, endpoint: endpoint, headers: headers, timeout: @options.request_timeout}
    HTTP::Client::Response.new(200, "{}", HTTP::Headers{"Content-Type" => "application/json"})
  end
end
{% end %}

private def settings
  {:host => "localhost", :port => 9200} of Symbol => String | Int32
end

describe "Elasticsearch::API::Client#with_options" do
  before_each { StubbedClient.sink.clear }

  it "merges child headers over the parent's headers" do
    parent = StubbedClient.new(settings).with_options(headers: {"X-A" => "parent", "X-B" => "parent"})
    child = parent.with_options(headers: {"X-B" => "child", "X-C" => "child"})

    child.options.headers["X-A"].should eq "parent"
    child.options.headers["X-B"].should eq "child"
    child.options.headers["X-C"].should eq "child"
  end

  it "does not change the parent" do
    parent = StubbedClient.new(settings).with_options(headers: {"X-B" => "parent"}, request_timeout: 30)
    child = parent.with_options(headers: {"X-B" => "child", "X-C" => "child"}, request_timeout: 1, opaque_id: "abc", api_key: "k", ignore: [404])

    parent.options.headers["X-B"].should eq "parent"
    parent.options.headers.has_key?("X-C").should be_false
    parent.options.request_timeout.should eq 30.seconds
    parent.options.opaque_id.should be_nil
    parent.options.api_key.should be_nil
    parent.options.ignore.should be_empty
    child.should_not be(parent)
  end

  it "overrides the timeout and inherits it when not given" do
    parent = StubbedClient.new(settings).with_options(request_timeout: 30)
    parent.with_options(request_timeout: 2.5).options.request_timeout.should eq 2.5.seconds
    parent.with_options(headers: {"X-A" => "1"}).options.request_timeout.should eq 30.seconds
  end

  it "shares the parent's settings" do
    parent = StubbedClient.new(settings)
    parent.with_options(request_timeout: 1).settings.should be(parent.settings)
  end

  it "sends opaque id and API key headers" do
    child = StubbedClient.new(settings).with_options(opaque_id: "req-1", api_key: "secret")
    child.perform_request("GET", "_cluster/health")

    sent = StubbedClient.sink.last
    sent[:headers]["X-Opaque-Id"].should eq "req-1"
    sent[:headers]["Authorization"].should eq "ApiKey secret"
    sent[:headers]["Content-Type"].should eq "application/json"
  end

  it "applies options to every namespace, leaving the parent's namespaces untouched" do
    parent = StubbedClient.new(settings)
    child = parent.with_options(headers: {"X-Team" => "search"}, request_timeout: 5)

    child.cat.perform_request("GET", "_cat/health")
    child.cluster.perform_request("GET", "_cluster/health")
    child.indices.perform_request("PUT", "idx", {} of String => String, {"a" => "b"} of String => String | Nil)
    child.ingest.perform_request("GET", "_ingest/pipeline")
    child.nodes.perform_request("GET", "_nodes")
    child.snapshot.perform_request("GET", "_snapshot")
    child.tasks.perform_request("GET", "_tasks")

    StubbedClient.sink.size.should eq 7
    StubbedClient.sink.each do |sent|
      sent[:headers]["X-Team"].should eq "search"
      sent[:timeout].should eq 5.seconds
    end

    StubbedClient.sink.clear
    parent.cat.perform_request("GET", "_cat/health")
    StubbedClient.sink.last[:headers].has_key?("X-Team").should be_false
    StubbedClient.sink.last[:timeout].should be_nil
  end

  it "works on a namespace client directly" do
    child = StubbedClient.new(settings).indices.with_options(headers: {"X-N" => "1"})
    child.perform_request("GET", "_all")
    StubbedClient.sink.last[:headers]["X-N"].should eq "1"
  end
end
