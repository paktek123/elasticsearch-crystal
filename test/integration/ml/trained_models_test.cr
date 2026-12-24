require "../../spec_helper"

describe "ML: trained models" do
  client = Elasticsearch::Test.client
  # Built into Elasticsearch, so no model has to be uploaded.
  model_id = "lang_ident_model_1"

  it "lists the built-in language identification model" do
    response = client.ml.get_trained_models.as(JSON::Any)
    response["trained_model_configs"].as_a.map(&.["model_id"].as_s).should contain model_id
  end

  it "gets trained model stats" do
    response = client.ml.get_trained_models_stats({:model_id => model_id}).as(JSON::Any)
    response["trained_model_stats"][0]["model_id"].as_s.should eq model_id
  end

  it "puts and deletes a model alias" do
    model_alias = "es_crystal_test_alias"
    begin
      response = client.ml.put_trained_model_alias({:model_id => model_id, :model_alias => model_alias, :reassign => true}).as(JSON::Any)
    rescue ex : Elasticsearch::AuthorizationError
      raise ex unless ex.message.try(&.includes?("license"))
      puts "Skipping model alias spec, rejected for licensing: #{ex.message}"
      next
    end
    response["acknowledged"].as_bool.should be_true
    response = client.ml.delete_trained_model_alias({:model_id => model_id, :model_alias => model_alias}).as(JSON::Any)
    response["acknowledged"].as_bool.should be_true
  end
end
