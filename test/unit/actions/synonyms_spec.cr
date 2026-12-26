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

  it "sends search_after in the query string" do
    client = Elasticsearch::Test::FakeClient.new
    client.synonyms.get_synonym({:id => "my-set", :search_after => "rule 1", :size => 20})

    request = client.recorder.last
    request.path.should eq("_synonyms/my-set")
    request.params.should eq({"search_after" => "rule 1", "size" => "20"})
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

describe "Synonyms: synonym rules" do
  body = {"synonyms" => "tv, television"}

  it "sends PUT _synonyms/{set_id}/{rule_id} with the body and refresh" do
    client = Elasticsearch::Test::FakeClient.new
    client.synonyms.put_synonym_rule({:set_id => "my-set", :rule_id => "tv", :body => body, :refresh => false})

    request = client.recorder.last
    request.method.should eq("PUT")
    request.path.should eq("_synonyms/my-set/tv")
    request.params.should eq({"refresh" => "false"})
    request.body.should eq(body.to_json)
  end

  it "sends GET _synonyms/{set_id}/{rule_id}" do
    client = Elasticsearch::Test::FakeClient.new
    client.synonyms.get_synonym_rule({:set_id => "my-set", :rule_id => "tv"})

    request = client.recorder.last
    request.method.should eq("GET")
    request.path.should eq("_synonyms/my-set/tv")
    request.params.should be_empty
    request.body.should be_nil
  end

  it "sends DELETE _synonyms/{set_id}/{rule_id} with refresh" do
    client = Elasticsearch::Test::FakeClient.new
    client.synonyms.delete_synonym_rule({:set_id => "my-set", :rule_id => "tv", :refresh => true})

    request = client.recorder.last
    request.method.should eq("DELETE")
    request.path.should eq("_synonyms/my-set/tv")
    request.params.should eq({"refresh" => "true"})
    request.body.should be_nil
  end

  it "percent-encodes each id" do
    client = Elasticsearch::Test::FakeClient.new
    client.synonyms.get_synonym_rule({:set_id => "a/b", :rule_id => "c?d e"})

    client.recorder.last.path.should eq("_synonyms/a%2Fb/c%3Fd%20e")
  end

  it "raises without a request for a missing or unusable id, a missing body or an unknown param" do
    client = Elasticsearch::Test::FakeClient.new

    expect_raises(ArgumentError, "set_id") { client.synonyms.put_synonym_rule({:rule_id => "tv", :body => body}) }
    expect_raises(ArgumentError, "rule_id") { client.synonyms.put_synonym_rule({:set_id => "my-set", :body => body}) }
    expect_raises(ArgumentError, "body") { client.synonyms.put_synonym_rule({:set_id => "my-set", :rule_id => "tv"}) }
    expect_raises(ArgumentError, "set_id") { client.synonyms.get_synonym_rule({:set_id => "", :rule_id => "tv"}) }
    expect_raises(ArgumentError, "rule_id") { client.synonyms.get_synonym_rule({:set_id => "my-set"}) }
    expect_raises(ArgumentError, "rule_id") { client.synonyms.delete_synonym_rule({:set_id => "my-set", :rule_id => ".."}) }
    expect_raises(ArgumentError, "refresh") { client.synonyms.get_synonym_rule({:set_id => "my-set", :rule_id => "tv", :refresh => "true"}) }
    client.recorder.requests.should be_empty
  end
end
