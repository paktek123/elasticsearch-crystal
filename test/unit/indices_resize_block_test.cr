require "../spec_helper_base"
require "./support/fake_transport"

describe "Indices resize and block APIs: argument validation" do
  client = Elasticsearch::Test::Client.new({:host => "localhost", :port => 9250})

  it "split requires index and target" do
    expect_raises(ArgumentError) { client.indices.split({:index => "test"}) }
    expect_raises(ArgumentError) { client.indices.split({:target => "test2"}) }
  end

  it "clone requires index and target" do
    expect_raises(ArgumentError) { client.indices.clone({:index => "test"}) }
    expect_raises(ArgumentError) { client.indices.clone({:target => "test2"}) }
  end

  it "add_block requires index and block" do
    expect_raises(ArgumentError) { client.indices.add_block({:index => "test"}) }
    expect_raises(ArgumentError) { client.indices.add_block({:block => "write"}) }
  end

  it "resolve_index requires name" do
    expect_raises(ArgumentError) { client.indices.resolve_index }
  end

  describe "request shape and path safety" do
    fake = Elasticsearch::Test::FakeClient.new

    before_each do
      fake.recorder.requests.clear
      fake.recorder.respond_with
    end

    it "split builds PUT <index>/_split/<target> with params and body" do
      fake.indices.split({:index => "src", :target => "dst", :timeout => "1m", :body => {"settings" => {"index.number_of_shards" => 2}}})
      r = fake.recorder.last
      r.method.should eq "PUT"
      r.path.should eq "src/_split/dst"
      r.params["timeout"].should eq "1m"
      r.body.should eq %({"settings":{"index.number_of_shards":2}})
    end

    it "clone builds PUT <index>/_clone/<target>" do
      fake.indices.clone({:index => "src", :target => "dst"})
      r = fake.recorder.last
      r.method.should eq "PUT"
      r.path.should eq "src/_clone/dst"
    end

    it "add_block builds PUT <index>/_block/<block>" do
      fake.indices.add_block({:index => "a,b", :block => "write", :master_timeout => "5s"})
      r = fake.recorder.last
      r.method.should eq "PUT"
      r.path.should eq "a,b/_block/write"
      r.params["master_timeout"].should eq "5s"
    end

    it "resolve_index builds GET _resolve/index/<name> and accepts ignore_unavailable and allow_no_indices" do
      fake.indices.resolve_index({:name => "te*", :ignore_unavailable => true, :allow_no_indices => true})
      r = fake.recorder.last
      r.method.should eq "GET"
      r.path.should eq "_resolve/index/te%2A"
      r.params.has_key?("ignore_unavailable").should be_true
      r.params.has_key?("allow_no_indices").should be_true
    end

    it "percent-encodes path characters instead of letting them reshape the URL" do
      fake.indices.split({:index => "src", :target => "x?wait_for_active_shards=0"})
      fake.recorder.last.path.should eq "src/_split/x%3Fwait_for_active_shards%3D0"
      fake.indices.clone({:index => "a/b", :target => "dst"})
      fake.recorder.last.path.should eq "a%2Fb/_clone/dst"
    end

    it "rejects lists and wildcards for single-index arguments" do
      expect_raises(ArgumentError) { fake.indices.split({:index => "*", :target => "dst"}) }
      expect_raises(ArgumentError) { fake.indices.split({:index => "a,b", :target => "dst"}) }
      expect_raises(ArgumentError) { fake.indices.clone({:index => "src", :target => "_all"}) }
    end

    it "add_block rejects wildcards, _all and unknown block names" do
      expect_raises(ArgumentError) { fake.indices.add_block({:index => "*", :block => "write"}) }
      expect_raises(ArgumentError) { fake.indices.add_block({:index => "a,*", :block => "write"}) }
      expect_raises(ArgumentError) { fake.indices.add_block({:index => "_all", :block => "write"}) }
      expect_raises(ArgumentError) { fake.indices.add_block({:index => "a", :block => "wirte"}) }
      fake.recorder.requests.size.should eq 0
    end

    it "rejects . and .. as index or target names" do
      expect_raises(ArgumentError) { fake.indices.add_block({:index => "..", :block => "write"}) }
      expect_raises(ArgumentError) { fake.indices.add_block({:index => ".", :block => "write"}) }
      expect_raises(ArgumentError) { fake.indices.split({:index => "src", :target => ".."}) }
      expect_raises(ArgumentError) { fake.indices.clone({:index => "..", :target => "dst"}) }
      fake.recorder.requests.size.should eq 0
    end

    it "add_block and resolve_index accept an Array of names" do
      fake.indices.add_block({:index => ["a", "b"], :block => "read"})
      fake.recorder.last.path.should eq "a,b/_block/read"
      fake.indices.resolve_index({:name => ["a", "b"]})
      fake.recorder.last.path.should eq "_resolve/index/a,b"
    end
  end
end
