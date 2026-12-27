require "../support/fake_transport"

describe "ML trained model upload request construction (fake transport)" do
  client = Elasticsearch::Test::FakeClient.new

  before_each do
    client.recorder.requests.clear
    client.recorder.respond_with
  end

  it "puts a definition part, including part 0" do
    client.ml.put_trained_model_definition_part({:model_id => "m1", :part => 0, :body => {"definition" => "eA==", "total_definition_length" => 1, "total_parts" => 1}})
    r = client.recorder.last
    r.method.should eq "PUT"
    r.path.should eq "_ml/trained_models/m1/definition/0"
    r.params.should be_empty
    r.body.should eq %({"definition":"eA==","total_definition_length":1,"total_parts":1})
  end

  it "puts a vocabulary" do
    client.ml.put_trained_model_vocabulary({:model_id => "m1", :body => {"vocabulary" => ["a"], "merges" => ["b c"]}})
    r = client.recorder.last
    r.method.should eq "PUT"
    r.path.should eq "_ml/trained_models/m1/vocabulary"
    r.params.should be_empty
    r.body.should eq %({"vocabulary":["a"],"merges":["b c"]})
  end

  it "percent-encodes the model ID and keeps the caller's arguments" do
    arguments = {:model_id => "a/b?c#", :body => {"vocabulary" => ["a"]}}
    client.ml.put_trained_model_vocabulary(arguments)
    client.recorder.last.path.should eq "_ml/trained_models/a%2Fb%3Fc%23/vocabulary"
    arguments[:model_id].should eq "a/b?c#"
  end

  it "rejects missing arguments" do
    expect_raises(ArgumentError) { client.ml.put_trained_model_definition_part({:part => 0, :body => {"total_parts" => 1}}) }
    expect_raises(ArgumentError) { client.ml.put_trained_model_definition_part({:model_id => "m1", :body => {"total_parts" => 1}}) }
    expect_raises(ArgumentError) { client.ml.put_trained_model_definition_part({:model_id => "m1", :part => 0}) }
    expect_raises(ArgumentError) { client.ml.put_trained_model_vocabulary({:body => {"vocabulary" => ["a"]}}) }
    expect_raises(ArgumentError) { client.ml.put_trained_model_vocabulary({:model_id => "m1"}) }
    client.recorder.requests.should be_empty
  end
end
