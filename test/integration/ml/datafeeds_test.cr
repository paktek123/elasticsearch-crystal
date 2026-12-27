require "../../spec_helper"

describe "ML: datafeeds" do
  client = Elasticsearch::Test.client
  job_id = "es_crystal_test_datafeed_job"
  datafeed_id = "es_crystal_test_datafeed"
  index = "es_crystal_test_datafeed_source"

  # Anomaly detection is not covered by the basic license, so this only runs against a
  # cluster that is known to have a trial or platinum license.
  if ENV["ES_TEST_TRIAL"]? == "1"
    it "creates, previews, starts, stops and deletes a datafeed" do
      job = {
        "analysis_config"  => {"bucket_span" => "15m", "detectors" => [{"function" => "count"}]},
        "data_description" => {"time_field" => "timestamp"},
      }

      begin
        client.indices.create({:index => index, :body => {
          "mappings" => {"properties" => {"timestamp" => {"type" => "date"}}},
        }})
        (0..2).each do |i|
          client.index({:index => index, :id => i.to_s, :body => {"timestamp" => 1_700_000_000_000_i64 + i * 900_000}, :refresh => true})
        end

        client.ml.put_job({:job_id => job_id, :body => job})
        body = {"job_id" => job_id, "indices" => [index]}
        client.ml.put_datafeed({:datafeed_id => datafeed_id, :body => body}).as(JSON::Any)["datafeed_id"].as_s.should eq datafeed_id
        client.ml.get_datafeeds({:datafeed_id => datafeed_id}).as(JSON::Any)["datafeeds"][0]["job_id"].as_s.should eq job_id
        updated = client.ml.update_datafeed({:datafeed_id => datafeed_id, :body => {"scroll_size" => 500}}).as(JSON::Any)
        updated["scroll_size"].as_i.should eq 500
        client.ml.preview_datafeed({:datafeed_id => datafeed_id}).as(JSON::Any).as_a.should_not be_empty

        client.ml.open_job({:job_id => job_id})
        client.ml.start_datafeed({:datafeed_id => datafeed_id, :start => "0"}).as(JSON::Any)["started"].as_bool.should be_true
        client.ml.get_datafeed_stats({:datafeed_id => datafeed_id}).as(JSON::Any)["datafeeds"][0]["datafeed_id"].as_s.should eq datafeed_id
        client.ml.stop_datafeed({:datafeed_id => datafeed_id}).as(JSON::Any)["stopped"].as_bool.should be_true
        client.ml.delete_datafeed({:datafeed_id => datafeed_id}).as(JSON::Any)["acknowledged"].as_bool.should be_true
      ensure
        client.ml.delete_datafeed({:datafeed_id => datafeed_id, :force => true, :ignore => [403, 404]})
        client.ml.delete_job({:job_id => job_id, :force => true, :ignore => [403, 404]})
        client.indices.delete({:index => index, :ignore_unavailable => true, :ignore => [404]})
      end
    end
  else
    pending "creates, previews, starts, stops and deletes a datafeed (needs a trial or platinum license; set ES_TEST_TRIAL=1)" { }
  end
end
