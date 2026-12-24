require "../support/fake_transport"

describe "ML trained model request construction (fake transport)" do
  client = Elasticsearch::Test::FakeClient.new

  before_each do
    client.recorder.requests.clear
    client.recorder.respond_with
  end

  it "puts a trained model" do
    client.ml.put_trained_model({:model_id => "m1", :body => {"input" => "x"}, :defer_definition_decompression => true, :wait_for_completion => true})
    r = client.recorder.last
    r.method.should eq "PUT"
    r.path.should eq "_ml/trained_models/m1"
    r.body.should eq %({"input":"x"})
    r.params.should eq({"defer_definition_decompression" => "true", "wait_for_completion" => "true"})
  end

  it "gets all trained models or a list of them" do
    client.ml.get_trained_models
    r = client.recorder.last
    r.method.should eq "GET"
    r.path.should eq "_ml/trained_models"
    r.params.should be_empty

    client.ml.get_trained_models({:model_id => ["m1", "m2"], :allow_no_match => true, :decompress_definition => false,
                                  :exclude_generated => true, :from => 1, :include => "definition", :size => 2, :tags => "a,b"})
    r = client.recorder.last
    r.path.should eq "_ml/trained_models/m1,m2"
    r.params.should eq({"allow_no_match" => "true", "decompress_definition" => "false", "exclude_generated" => "true",
                        "from" => "1", "include" => "definition", "size" => "2", "tags" => "a,b"})
  end

  it "gets trained model stats with and without a model ID" do
    client.ml.get_trained_models_stats
    r = client.recorder.last
    r.method.should eq "GET"
    r.path.should eq "_ml/trained_models/_stats"

    client.ml.get_trained_models_stats({:model_id => "m1", :allow_no_match => true, :from => 1, :size => 2})
    r = client.recorder.last
    r.path.should eq "_ml/trained_models/m1/_stats"
    r.params.should eq({"allow_no_match" => "true", "from" => "1", "size" => "2"})
  end

  it "deletes a trained model" do
    client.ml.delete_trained_model({:model_id => "m1", :force => true, :timeout => "5s"})
    r = client.recorder.last
    r.method.should eq "DELETE"
    r.path.should eq "_ml/trained_models/m1"
    r.params.should eq({"force" => "true", "timeout" => "5s"})
  end

  it "puts and deletes a model alias" do
    client.ml.put_trained_model_alias({:model_id => "m1", :model_alias => "a1", :reassign => true})
    r = client.recorder.last
    r.method.should eq "PUT"
    r.path.should eq "_ml/trained_models/m1/model_aliases/a1"
    r.params.should eq({"reassign" => "true"})
    r.body.should be_nil

    client.ml.delete_trained_model_alias({:model_id => "m1", :model_alias => "a1"})
    r = client.recorder.last
    r.method.should eq "DELETE"
    r.path.should eq "_ml/trained_models/m1/model_aliases/a1"
    r.params.should be_empty
  end

  it "percent-encodes path ids" do
    client.ml.delete_trained_model({:model_id => "a/b?c#"})
    client.recorder.last.path.should eq "_ml/trained_models/a%2Fb%3Fc%23"
    client.ml.put_trained_model_alias({:model_id => "a b", :model_alias => "x/y"})
    client.recorder.last.path.should eq "_ml/trained_models/a%20b/model_aliases/x%2Fy"
  end

  it "does not remove path ids from the caller's arguments" do
    arguments = {:model_id => "m1", :model_alias => "a1"}
    client.ml.put_trained_model_alias(arguments)
    arguments.should eq({:model_id => "m1", :model_alias => "a1"})
  end

  it "rejects missing, blank and dot-segment ids, and a missing body" do
    expect_raises(ArgumentError) { client.ml.put_trained_model({:body => {"a" => "b"}}) }
    expect_raises(ArgumentError) { client.ml.put_trained_model({:model_id => "m1"}) }
    expect_raises(ArgumentError) { client.ml.get_trained_models({:model_id => ""}) }
    expect_raises(ArgumentError) { client.ml.get_trained_models_stats({:model_id => ".."}) }
    expect_raises(ArgumentError) { client.ml.delete_trained_model }
    expect_raises(ArgumentError) { client.ml.delete_trained_model({:model_id => "."}) }
    expect_raises(ArgumentError) { client.ml.put_trained_model_alias({:model_id => "m1"}) }
    expect_raises(ArgumentError) { client.ml.delete_trained_model_alias({:model_alias => "a1"}) }
    client.recorder.requests.should be_empty
  end
end
