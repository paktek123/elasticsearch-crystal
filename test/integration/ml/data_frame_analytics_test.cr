require "../../spec_helper"

describe "ML: data frame analytics" do
  client = Elasticsearch::Test.client
  id = "es_crystal_test_analytics"
  source = "es_crystal_test_analytics_source"
  dest = "es_crystal_test_analytics_dest"

  # Machine learning is not covered by the basic license, so this only runs against a
  # cluster that is known to have a trial or paid license.
  if ENV["ES_TEST_TRIAL"]? == "1"
    it "puts, gets, updates and deletes an outlier detection job" do
      job = {
        "source"   => {"index" => source},
        "dest"     => {"index" => dest},
        "analysis" => {"outlier_detection" => {} of String => String},
      }

      client.index({:index => source, :id => "1", :body => {"x" => 1, "y" => 2}, :refresh => true})

      begin
        client.ml.put_data_frame_analytics({:id => id, :body => job}).as(JSON::Any)["id"].as_s.should eq id
        client.ml.get_data_frame_analytics({:id => id}).as(JSON::Any)["data_frame_analytics"][0]["id"].as_s.should eq id
        client.ml.get_data_frame_analytics_stats({:id => id}).as(JSON::Any)["data_frame_analytics"][0]["id"].as_s.should eq id
        updated = client.ml.update_data_frame_analytics({:id => id, :body => {"description" => "updated"}}).as(JSON::Any)
        updated["description"].as_s.should eq "updated"
        client.ml.delete_data_frame_analytics({:id => id}).as(JSON::Any)["acknowledged"].as_bool.should be_true
      ensure
        client.ml.delete_data_frame_analytics({:id => id, :force => true, :ignore => [403, 404]})
      end
    end
  else
    pending "puts, gets, updates and deletes an outlier detection job (needs a trial or paid license; set ES_TEST_TRIAL=1)" { }
  end
end
