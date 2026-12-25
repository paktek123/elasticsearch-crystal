require "../../spec_helper"

# Downloads ELSER and deploys it, so it needs a trial or platinum license, an ML node
# and access to ml-models.elastic.co. Run with ES_TEST_ML_DEPLOY=1.
describe "ML: trained model deployments" do
  client = Elasticsearch::Test.client
  model_id = ".elser_model_2"
  deployment_id = "es_crystal_test_deployment"

  it "starts, updates, uses and stops an ELSER deployment" do
    pending!("set ES_TEST_ML_DEPLOY=1 to run") unless ENV["ES_TEST_ML_DEPLOY"]? == "1"

    # Start the download unless the model is already there, then wait for it.
    existing = client.ml.get_trained_models({:model_id => model_id, :allow_no_match => true}).as(JSON::Any) rescue nil
    if existing.nil? || existing["count"].as_i == 0
      client.ml.put_trained_model({:model_id => model_id, :body => {"input" => {"field_names" => ["text_field"]}}})
    end
    downloaded = 120.times.any? do
      response = client.ml.get_trained_models({:model_id => model_id, :include => "definition_status"}).as(JSON::Any)
      done = response["trained_model_configs"][0]["fully_defined"]?.try(&.as_bool) || false
      sleep 5.seconds unless done
      done
    end
    downloaded.should be_true

    begin
      response = client.ml.start_trained_model_deployment({:model_id => model_id, :deployment_id => deployment_id,
                                                           :wait_for => "started", :timeout => "5m"}).as(JSON::Any)
      response["assignment"]["task_parameters"]["deployment_id"].as_s.should eq deployment_id

      client.ml.update_trained_model_deployment({:model_id => deployment_id, :body => {"number_of_allocations" => 1}})

      response = client.ml.infer_trained_model({:model_id => deployment_id,
                                                :body     => {"docs" => [{"text_field" => "hello world"}]}}).as(JSON::Any)
      response["inference_results"][0]["predicted_value"].as_h.should_not be_empty

      response = client.ml.clear_trained_model_deployment_cache({:model_id => deployment_id}).as(JSON::Any)
      response["cleared"].as_bool.should be_true
    ensure
      client.ml.stop_trained_model_deployment({:model_id => deployment_id, :allow_no_match => true, :force => true})
    end
  end
end
