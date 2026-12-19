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
end
