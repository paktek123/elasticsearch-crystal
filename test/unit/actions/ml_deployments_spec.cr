require "../support/fake_transport"

describe "ML trained model deployment request construction (fake transport)" do
  client = Elasticsearch::Test::FakeClient.new

  before_each do
    client.recorder.requests.clear
    client.recorder.respond_with
  end

  it "starts a deployment" do
    client.ml.start_trained_model_deployment({:model_id => "m1"})
    r = client.recorder.last
    r.method.should eq "POST"
    r.path.should eq "_ml/trained_models/m1/deployment/_start"
    r.params.should be_empty
    r.body.should be_nil

    client.ml.start_trained_model_deployment({:model_id => "m1", :cache_size => "1mb", :deployment_id => "d1",
                                              :number_of_allocations => 2, :priority => "low", :queue_capacity => 10,
                                              :threads_per_allocation => 4, :timeout => "1m", :wait_for => "started",
                                              :body => {"adaptive_allocations" => {"enabled" => true}}})
    r = client.recorder.last
    r.params.should eq({"cache_size" => "1mb", "deployment_id" => "d1", "number_of_allocations" => "2",
                        "priority" => "low", "queue_capacity" => "10", "threads_per_allocation" => "4",
                        "timeout" => "1m", "wait_for" => "started"})
    r.body.should eq %({"adaptive_allocations":{"enabled":true}})
  end

  it "stops a deployment" do
    client.ml.stop_trained_model_deployment({:model_id => "m1", :allow_no_match => true, :force => true})
    r = client.recorder.last
    r.method.should eq "POST"
    r.path.should eq "_ml/trained_models/m1/deployment/_stop"
    r.params.should eq({"allow_no_match" => "true", "force" => "true"})
    r.body.should be_nil
  end

  it "updates a deployment with a query param or a body" do
    client.ml.update_trained_model_deployment({:model_id => "m1", :number_of_allocations => 3})
    r = client.recorder.last
    r.method.should eq "POST"
    r.path.should eq "_ml/trained_models/m1/deployment/_update"
    r.params.should eq({"number_of_allocations" => "3"})
    r.body.should be_nil

    client.ml.update_trained_model_deployment({:model_id => "m1", :body => {"number_of_allocations" => 3}})
    r = client.recorder.last
    r.params.should be_empty
    r.body.should eq %({"number_of_allocations":3})
  end

  it "clears the deployment cache" do
    client.ml.clear_trained_model_deployment_cache({:model_id => "m1"})
    r = client.recorder.last
    r.method.should eq "POST"
    r.path.should eq "_ml/trained_models/m1/deployment/cache/_clear"
    r.params.should be_empty
    r.body.should be_nil
  end

  it "infers with a trained model" do
    client.ml.infer_trained_model({:model_id => "m1", :timeout => "30s", :body => {"docs" => [{"text_field" => "hi"}]}})
    r = client.recorder.last
    r.method.should eq "POST"
    r.path.should eq "_ml/trained_models/m1/_infer"
    r.params.should eq({"timeout" => "30s"})
    r.body.should eq %({"docs":[{"text_field":"hi"}]})
  end

  it "percent-encodes the model id" do
    client.ml.start_trained_model_deployment({:model_id => "a/b?c#"})
    client.recorder.last.path.should eq "_ml/trained_models/a%2Fb%3Fc%23/deployment/_start"
    client.ml.stop_trained_model_deployment({:model_id => "a b"})
    client.recorder.last.path.should eq "_ml/trained_models/a%20b/deployment/_stop"
    client.ml.update_trained_model_deployment({:model_id => "a/b"})
    client.recorder.last.path.should eq "_ml/trained_models/a%2Fb/deployment/_update"
    client.ml.clear_trained_model_deployment_cache({:model_id => "a/b"})
    client.recorder.last.path.should eq "_ml/trained_models/a%2Fb/deployment/cache/_clear"
    client.ml.infer_trained_model({:model_id => "a/b", :body => {"docs" => [] of String}})
    client.recorder.last.path.should eq "_ml/trained_models/a%2Fb/_infer"
  end

  it "rejects missing and dot-segment ids, and a missing inference body" do
    expect_raises(ArgumentError) { client.ml.start_trained_model_deployment }
    expect_raises(ArgumentError) { client.ml.stop_trained_model_deployment({:model_id => ""}) }
    expect_raises(ArgumentError) { client.ml.update_trained_model_deployment({:model_id => ".."}) }
    expect_raises(ArgumentError) { client.ml.clear_trained_model_deployment_cache({:model_id => "."}) }
    expect_raises(ArgumentError) { client.ml.infer_trained_model({:body => {"docs" => "x"}}) }
    expect_raises(ArgumentError) { client.ml.infer_trained_model({:model_id => "m1"}) }
    client.recorder.requests.should be_empty
  end
end
