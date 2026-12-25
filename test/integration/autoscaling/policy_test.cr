require "../../spec_helper"

describe "Autoscaling: policies" do
  client = Elasticsearch::Test.client
  name = "es_crystal_test_autoscaling_policy"

  # Autoscaling is not covered by the basic license, so this only runs against a cluster
  # that is known to have a trial or Enterprise license.
  if ENV["ES_TEST_TRIAL"]? == "1"
    it "puts, gets and deletes a policy and gets the capacity" do
      policy = {"roles" => [] of String, "deciders" => {"fixed" => {} of String => String}}

      begin
        client.autoscaling.put_autoscaling_policy({:name => name, :body => policy}).as(JSON::Any)["acknowledged"].as_bool.should be_true
        client.autoscaling.get_autoscaling_policy({:name => name}).as(JSON::Any)["deciders"].as_h.has_key?("fixed").should be_true
        client.autoscaling.get_autoscaling_capacity.as(JSON::Any)["policies"].as_h.has_key?(name).should be_true
        client.autoscaling.delete_autoscaling_policy({:name => name}).as(JSON::Any)["acknowledged"].as_bool.should be_true
      ensure
        client.autoscaling.delete_autoscaling_policy({:name => name, :ignore => [403, 404]})
      end
    end
  else
    pending "puts, gets and deletes a policy (needs a trial or Enterprise license; set ES_TEST_TRIAL=1)" { }
  end
end
