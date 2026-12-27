require "../../spec_helper_base"
require "../support/fake_transport"

describe "indices.get_field_mapping, get_mapping and validate_query arguments" do
  fake = Elasticsearch::Test::FakeClient.new

  before_each do
    fake.recorder.requests.clear
    fake.recorder.respond_with
  end

  it "get_field_mapping takes :field or :fields as a String or an Array" do
    fake.indices.get_field_mapping({:index => "i", :field => "title"})
    fake.recorder.last.path.should eq "i/_mapping/field/title"

    fake.indices.get_field_mapping({:index => "i", :fields => "title"})
    fake.recorder.last.path.should eq "i/_mapping/field/title"

    fake.indices.get_field_mapping({:field => ["a", "b"]})
    fake.recorder.last.method.should eq "GET"
    fake.recorder.last.path.should eq "_mapping/field/a,b"
    fake.recorder.last.params.empty?.should be_true
  end

  it "get_field_mapping requires a field" do
    expect_raises(ArgumentError) { fake.indices.get_field_mapping({:index => "i"}) }
    fake.recorder.requests.empty?.should be_true
  end

  it "get_mapping and validate_query work without :index" do
    fake.indices.get_mapping
    fake.recorder.last.path.should eq "_mapping"

    fake.indices.validate_query({:q => "x"})
    fake.recorder.last.path.should eq "_validate/query"
    fake.recorder.last.params.should eq({"q" => "x"})
  end

  it "does not modify the caller's hash" do
    args = {:index => "i", :field => "title"}
    fake.indices.get_field_mapping(args)
    args.should eq({:index => "i", :field => "title"})

    mapping = {:index => "i"}
    fake.indices.get_mapping(mapping)
    mapping.should eq({:index => "i"})

    query = {:index => "i", :body => "{}"}
    fake.indices.validate_query(query)
    query.should eq({:index => "i", :body => "{}"})
  end

  it "cat.count and cluster.health accept wider hash types without modifying them" do
    args = {:index => "i"} of Symbol => String | Int64 | Nil
    fake.cat.count(args)
    fake.recorder.last.path.should eq "_cat/count/i"
    fake.cluster.health(args)
    fake.recorder.last.path.should eq "_cluster/health/i"
    args.should eq({:index => "i"})
  end

  it "methods copying their arguments accept Float64 and Array values" do
    fake.cat.health({:v => true, :h => "status"} of Symbol => Bool | String | Float64 | Nil)
    fake.recorder.last.params["h"].should eq "status"
    fake.snapshot.status({:repository => ["r"]})
    fake.recorder.last.path.should eq "_snapshot/r/_status"
  end

  it "raise ArgumentError for a :index that is not a non-blank name" do
    expect_raises(ArgumentError) { fake.indices.get_mapping({:index => nil}) }
    expect_raises(ArgumentError) { fake.indices.get_mapping({:index => " "}) }
    expect_raises(ArgumentError) { fake.indices.get_mapping({:index => 1}) }
    expect_raises(ArgumentError) { fake.indices.validate_query({:index => nil, :q => "x"}) }
    expect_raises(ArgumentError) { fake.indices.validate_query({:index => "", :q => "x"}) }
    expect_raises(ArgumentError) { fake.indices.validate_query({:index => 1}) }
    expect_raises(ArgumentError) { fake.indices.get_field_mapping({:index => nil, :field => "f"}) }
    expect_raises(ArgumentError) { fake.indices.get_field_mapping({:index => "", :field => "f"}) }
    expect_raises(ArgumentError) { fake.indices.get_field_mapping({:index => 1, :field => "f"}) }
    fake.recorder.requests.empty?.should be_true
  end

  it "give the same result when a hash is used again" do
    args = {:index => "i", :field => "f"}
    2.times { fake.indices.get_field_mapping(args) }
    fake.recorder.requests.map(&.path).should eq ["i/_mapping/field/f", "i/_mapping/field/f"]

    blank = {:index => ""}
    2.times do
      expect_raises(ArgumentError) { fake.indices.get_mapping(blank) }
      expect_raises(ArgumentError) { fake.indices.validate_query(blank) }
    end
    blank.should eq({:index => ""})
  end
end
