require "../../spec_helper_base"
require "../support/fake_transport"

describe "optional :index given as an Array of another type" do
  fake = Elasticsearch::Test::FakeClient.new
  names = JSON.parse(%(["a","b"])).as_a

  before_each do
    fake.recorder.requests.clear
    fake.recorder.respond_with
  end

  it "is sent comma-separated" do
    fake.indices.refresh({:index => names})
    fake.recorder.last.path.should eq "a,b/_refresh"

    fake.indices.recovery({:index => names})
    fake.recorder.last.path.should eq "a,b/_recovery"

    fake.indices.flush({:index => names})
    fake.recorder.last.path.should eq "a,b/_flush"

    fake.indices.forcemerge({:index => names})
    fake.recorder.last.path.should eq "a,b/_forcemerge"

    fake.indices.get_mapping({:index => names})
    fake.recorder.last.path.should eq "a,b/_mapping"

    fake.indices.get_alias({:index => names})
    fake.recorder.last.path.should eq "a,b/_alias"

    fake.indices.put_settings({:index => names, :body => "{}"})
    fake.recorder.last.path.should eq "a,b/_settings"

    fake.indices.validate_query({:index => names})
    fake.recorder.last.path.should eq "a,b/_validate/query"
  end

  it "rejects nil, an empty Array and blank names" do
    [nil, [] of JSON::Any, JSON.parse(%(["a",""])).as_a, JSON.parse(%([null])).as_a].each do |index|
      expect_raises(ArgumentError) { fake.indices.refresh({:index => index}) }
      expect_raises(ArgumentError) { fake.indices.flush({:index => index}) }
    end
    fake.recorder.requests.empty?.should be_true
  end
end
