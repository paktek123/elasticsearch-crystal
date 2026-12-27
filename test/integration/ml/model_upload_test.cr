require "../../spec_helper"
require "base64"

describe "ML: trained model upload" do
  client = Elasticsearch::Test.client
  model_id = "es_crystal_test_pytorch_model"

  # Uploading models is not covered by the basic license, so this only runs against a
  # cluster that is known to have a trial or platinum license. No model is uploaded.
  if ENV["ES_TEST_TRIAL"]? == "1"
    it "creates a pytorch model configuration, puts its vocabulary and a definition part, and deletes it" do
      config = {
        "model_type"       => "pytorch",
        "input"            => {"field_names" => ["text_field"]},
        "inference_config" => {"text_embedding" => {"tokenization" => {"bert" => {} of String => String}}},
      }
      vocabulary = {"vocabulary" => ["[PAD]", "[UNK]", "[CLS]", "[SEP]", "[MASK]", "hello"]}

      begin
        client.ml.put_trained_model({:model_id => model_id, :body => config}).as(JSON::Any)["model_id"].as_s.should eq model_id
        client.ml.put_trained_model_vocabulary({:model_id => model_id, :body => vocabulary}).as(JSON::Any)["acknowledged"].as_bool.should be_true
        # Placeholder bytes: the part is only stored, and would fail if the model were deployed.
        definition = "not a real model"
        part = {"definition" => Base64.strict_encode(definition), "total_definition_length" => definition.bytesize, "total_parts" => 1}
        client.ml.put_trained_model_definition_part({:model_id => model_id, :part => 0, :body => part}).as(JSON::Any)["acknowledged"].as_bool.should be_true
        client.ml.delete_trained_model({:model_id => model_id}).as(JSON::Any)["acknowledged"].as_bool.should be_true
      ensure
        client.ml.delete_trained_model({:model_id => model_id, :force => true, :ignore => [403, 404]})
      end
    end
  else
    pending "creates a pytorch model configuration, puts its vocabulary and a definition part, and deletes it (needs a trial or platinum license; set ES_TEST_TRIAL=1)" { }
  end
end
