require "../support/fake_transport"

describe "Indices API query params (fake transport)" do
  client = Elasticsearch::Test::FakeClient.new

  before_each do
    client.recorder.requests.clear
    client.recorder.respond_with
  end

  it "passes master_timeout and wait_for_active_shards on close" do
    client.indices.close({:index => "i", :master_timeout => "5s", :wait_for_active_shards => 1})
    r = client.recorder.last
    r.path.should eq "i/_close"
    r.params["master_timeout"].should eq "5s"
    r.params["wait_for_active_shards"].should eq "1"
  end

  it "passes dry_run and lazy on rollover" do
    client.indices.rollover({:alias => "a", :body => {"conditions" => {"max_docs" => 1}}, :dry_run => true, :lazy => false})
    r = client.recorder.last
    r.path.should eq "a/_rollover"
    r.params.should eq({"dry_run" => "true", "lazy" => "false"})
  end

  it "passes include_auto_calibration and vector_formats on segments" do
    client.indices.segments({:index => "i", :include_auto_calibration => true, :vector_formats => true})
    r = client.recorder.last
    r.path.should eq "i/_segments"
    r.params["include_auto_calibration"].should eq "true"
    r.params["vector_formats"].should eq "true"
  end

  it "sends the query params of put_template" do
    client.indices.put_template({:name => "t", :body => {"order" => 0}, :create => true, :master_timeout => "5s"})
    r = client.recorder.last
    r.path.should eq "_template/t"
    r.params.should eq({"create" => "true", "master_timeout" => "5s"})
  end

  it "still passes ignore_unavailable and allow_no_indices on stats" do
    client.indices.stats({:index => "i", :ignore_unavailable => true, :allow_no_indices => false})
    r = client.recorder.last
    r.path.should eq "i/_stats"
    r.params.should eq({"ignore_unavailable" => "true", "allow_no_indices" => "false"})
  end

  it "rejects removed params" do
    expect_raises(ArgumentError) { client.indices.close({:index => "i", :ignore_indices => "missing"}) }
    expect_raises(ArgumentError) { client.indices.get_settings({:index => "i", :prefix => "index."}) }
    client.recorder.requests.should be_empty
  end

  it "builds the get_settings path without a prefix segment" do
    client.indices.get_settings({:index => "i"})
    client.recorder.last.path.should eq "i/_settings"
  end
end
