require "../support/fake_transport"

describe "Synonyms: synonym sets" do
  body = {"synonyms_set" => [{"id" => "tv", "synonyms" => "tv, television"}]}

  it "sends PUT _synonyms/{id} with the body, refresh and append" do
    client = Elasticsearch::Test::FakeClient.new
    client.synonyms.put_synonym({:id => "my-set", :body => body, :refresh => false, :append => true})

    request = client.recorder.last
    request.method.should eq("PUT")
    request.path.should eq("_synonyms/my-set")
    request.params.should eq({"refresh" => "false", "append" => "true"})
    request.body.should eq(body.to_json)
  end

  it "sends GET _synonyms/{id} with from and size" do
    client = Elasticsearch::Test::FakeClient.new
    client.synonyms.get_synonym({:id => "my-set", :from => 5, :size => 20})

    request = client.recorder.last
    request.method.should eq("GET")
    request.path.should eq("_synonyms/my-set")
    request.params.should eq({"from" => "5", "size" => "20"})
    request.body.should be_nil
  end

  it "sends DELETE _synonyms/{id}" do
    client = Elasticsearch::Test::FakeClient.new
    client.synonyms.delete_synonym({:id => "my-set"})

    request = client.recorder.last
    request.method.should eq("DELETE")
    request.path.should eq("_synonyms/my-set")
    request.params.should be_empty
    request.body.should be_nil
  end

  it "sends GET _synonyms with from and size" do
    client = Elasticsearch::Test::FakeClient.new
    client.synonyms.get_synonyms_sets({:from => 1, :size => 2})

    request = client.recorder.last
    request.method.should eq("GET")
    request.path.should eq("_synonyms")
    request.params.should eq({"from" => "1", "size" => "2"})
    request.body.should be_nil
  end

  it "percent-encodes the id" do
    client = Elasticsearch::Test::FakeClient.new
    client.synonyms.get_synonym({:id => "a/b?c d"})

    client.recorder.last.path.should eq("_synonyms/a%2Fb%3Fc%20d")
  end

  it "raises without a request for a missing or unusable id, a missing body or an unknown param" do
    client = Elasticsearch::Test::FakeClient.new

    expect_raises(ArgumentError, "id") { client.synonyms.put_synonym({:body => body}) }
    expect_raises(ArgumentError, "body") { client.synonyms.put_synonym({:id => "my-set"}) }
    expect_raises(ArgumentError, "id") { client.synonyms.get_synonym }
    expect_raises(ArgumentError, "id") { client.synonyms.delete_synonym({:id => ""}) }
    expect_raises(ArgumentError, "id") { client.synonyms.delete_synonym({:id => ".."}) }
    expect_raises(ArgumentError, "refresh") { client.synonyms.delete_synonym({:id => "my-set", :refresh => true}) }
    client.recorder.requests.should be_empty
  end
end
