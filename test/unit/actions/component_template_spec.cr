require "../support/fake_transport"

# Component template request construction: method, path, query params and body, no cluster needed.
describe "Cluster component templates (fake transport)" do
  client = Elasticsearch::Test::FakeClient.new

  before_each do
    client.recorder.requests.clear
    client.recorder.respond_with
  end

  it "put_component_template sends PUT with the body and query params" do
    client.cluster.put_component_template({:name => "c1", :create => true, :cause => "test", :master_timeout => "5s",
                                           :body => {"template" => {} of String => String}})
    r = client.recorder.last
    r.method.should eq "PUT"
    r.path.should eq "_component_template/c1"
    r.params.should eq({"create" => "true", "cause" => "test", "master_timeout" => "5s"})
    r.body.should eq %({"template":{}})
  end

  it "get_component_template works with and without a name" do
    client.cluster.get_component_template
    client.recorder.last.method.should eq "GET"
    client.recorder.last.path.should eq "_component_template"
    client.cluster.get_component_template({:name => "c1", :flat_settings => true, :settings_filter => "index.*",
                                           :include_defaults => true, :local => true, :master_timeout => "5s"})
    r = client.recorder.last
    r.path.should eq "_component_template/c1"
    r.params.should eq({"flat_settings" => "true", "settings_filter" => "index.*", "include_defaults" => "true",
                        "local" => "true", "master_timeout" => "5s"})
    r.body.should be_nil
  end

  it "delete_component_template sends DELETE" do
    client.cluster.delete_component_template({:name => "c1", :timeout => "1s", :master_timeout => "5s"})
    r = client.recorder.last
    r.method.should eq "DELETE"
    r.path.should eq "_component_template/c1"
    r.params.should eq({"timeout" => "1s", "master_timeout" => "5s"})
    r.body.should be_nil
  end

  it "exists_component_template sends HEAD and returns true on 200" do
    client.cluster.exists_component_template({:name => "c1", :local => true, :master_timeout => "5s"}).should be_true
    r = client.recorder.last
    r.method.should eq "HEAD"
    r.path.should eq "_component_template/c1"
    r.params.should eq({"local" => "true", "master_timeout" => "5s"})
    r.body.should be_nil
  end

  it "percent-encodes the name" do
    client.cluster.put_component_template({:name => "a/b?c", :body => {} of String => String})
    client.recorder.last.path.should eq "_component_template/a%2Fb%3Fc"
    client.cluster.get_component_template({:name => "a/b"})
    client.recorder.last.path.should eq "_component_template/a%2Fb"
    client.cluster.delete_component_template({:name => "a/b"})
    client.recorder.last.path.should eq "_component_template/a%2Fb"
    client.cluster.exists_component_template({:name => "a/b"})
    client.recorder.last.path.should eq "_component_template/a%2Fb"
  end

  it "rejects blank, dot and dot-dot names before sending a request" do
    ["", "  ", ".", ".."].each do |bad|
      expect_raises(ArgumentError) { client.cluster.put_component_template({:name => bad, :body => {} of String => String}) }
      expect_raises(ArgumentError) { client.cluster.delete_component_template({:name => bad}) }
      expect_raises(ArgumentError) { client.cluster.exists_component_template({:name => bad}) }
    end
    expect_raises(ArgumentError) { client.cluster.get_component_template({:name => "."}) }
    expect_raises(ArgumentError) { client.cluster.get_component_template({:name => "c1,.."}) }
    client.recorder.requests.should be_empty
  end

  it "raises when required arguments are missing" do
    expect_raises(ArgumentError) { client.cluster.put_component_template({:body => {} of String => String, :cause => "x"}) }
    expect_raises(ArgumentError) { client.cluster.put_component_template({:name => "c1"}) }
    expect_raises(ArgumentError) { client.cluster.delete_component_template }
    expect_raises(ArgumentError) { client.cluster.exists_component_template }
    client.recorder.requests.should be_empty
  end
end
