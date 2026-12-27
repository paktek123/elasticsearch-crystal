require "../spec_helper_base"
require "./support/fake_transport"

# ES 8 and 9 have no mapping types: these actions must not put one in the URL path.
describe "Typeless document API paths" do
  fake = Elasticsearch::Test::FakeClient.new

  before_each do
    fake.recorder.requests.clear
    fake.recorder.respond_with
  end

  {
    {"explain", {:index => "i", :id => "1", :body => {"query" => {"match_all" => {} of String => String}}}, "GET", "i/_explain/1"},
    {"get_source", {:index => "i", :id => "1"}, "GET", "i/_source/1"},
    {"update", {:index => "i", :id => "1", :body => {"doc" => {"a" => 1}}}, "POST", "i/_update/1"},
  }.each do |name, args, method, path|
    it "#{name} builds #{method} #{path} and ignores a given :type" do
      case name
      when "explain"    then fake.explain(args)
      when "get_source" then fake.get_source(args)
      else                   fake.update(args)
      end
      fake.recorder.last.method.should eq method
      fake.recorder.last.path.should eq path
      fake.recorder.last.params.has_key?("type").should be_false
    end
  end

  it "mget, mtermvectors, termvectors and search_shards need no type" do
    fake.mget({:index => "i", :body => {"ids" => ["1"]}})
    fake.recorder.last.path.should eq "i/_mget"
    fake.mtermvectors({:index => "i", :body => {"ids" => ["1"]}})
    fake.recorder.last.path.should eq "i/_mtermvectors"
    fake.termvectors({:index => "i", :id => "1"})
    fake.recorder.last.path.should eq "i/_termvectors/1"
    fake.termvectors({:index => "i", :body => {"doc" => {"a" => "b"}}})
    fake.recorder.last.path.should eq "i/_termvectors"
    fake.search_shards({:index => "i"})
    fake.recorder.last.path.should eq "i/_search_shards"
  end

  body = {"a" => "b"}

  it "index uses POST <index>/_doc without :id, or with a nil :id" do
    fake.index({:index => "i", :body => body})
    fake.index({:index => "i", :id => nil, :body => body})
    fake.index_with_meta({:index => "i", :body => body})
    fake.recorder.requests.map { |r| {r.method, r.path} }.should eq [{"POST", "i/_doc"}] * 3
  end

  it "index uses PUT <index>/_doc/<id>, or the given :type" do
    fake.index({:index => "i", :id => "1", :body => body})
    fake.recorder.last.method.should eq "PUT"
    fake.recorder.last.path.should eq "i/_doc/1"
    fake.index({:index => "i", :type => "t", :id => "1", :body => body})
    fake.recorder.last.path.should eq "i/t/1"
  end

  it "index raises ArgumentError without :body or :index" do
    expect_raises(ArgumentError) { fake.index({:index => "i", :id => "1"}) }
    expect_raises(ArgumentError) { fake.index({:id => "1", :body => body}) }
    fake.recorder.requests.should be_empty
  end

  it "get, exists and delete default to _doc and keep a given :type" do
    {nil => "i/_doc/1", "t" => "i/t/1"}.each do |type, path|
      args = {:index => "i", :id => "1"}
      args[:type] = type if type
      given = args.dup

      fake.get(args)
      fake.recorder.last.method.should eq "GET"
      fake.recorder.last.path.should eq path
      args.should eq given

      fake.get_with_meta(args)
      fake.recorder.last.path.should eq path

      fake.exists(args).should be_true
      fake.recorder.last.method.should eq "HEAD"
      fake.recorder.last.path.should eq path
      args.should eq given

      fake.delete(args)
      fake.recorder.last.method.should eq "DELETE"
      fake.recorder.last.path.should eq path
      fake.recorder.last.params.should be_empty
    end
  end

  it "the typed variants work without :type" do
    reply = ->(json : String) do
      fake.recorder.response = Elasticsearch::API::Common::JsonResponse.new(200, JSON.parse(json), HTTP::Headers.new)
    end
    reply.call(%({"_index":"i","_id":"1","found":true,"_source":{"a":"b"}}))
    fake.get_as(Hash(String, String), {:index => "i", :id => "1"}).source.should eq body
    fake.recorder.last.path.should eq "i/_doc/1"

    reply.call(%({"_index":"i","_id":"1","_version":1,"result":"created"}))
    fake.index_as({:index => "i", :body => body}).id.should eq "1"
    fake.recorder.last.path.should eq "i/_doc"

    fake.delete_as({:index => "i", :id => "1"}).id.should eq "1"
    fake.recorder.last.path.should eq "i/_doc/1"
  end
end
