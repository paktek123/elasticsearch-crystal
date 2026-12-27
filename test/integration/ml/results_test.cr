require "../../spec_helper"

describe "ML: anomaly detection results" do
  client = Elasticsearch::Test.client
  job_id = "es_crystal_test_job_results"

  # Anomaly detection is not covered by the basic license, so this only runs against a
  # cluster that is known to have a trial or platinum license.
  if ENV["ES_TEST_TRIAL"]? == "1"
    it "reads the results of a job" do
      job = {
        "analysis_config"  => {"bucket_span" => "15m", "detectors" => [{"function" => "count"}]},
        "data_description" => {"time_field" => "timestamp", "time_format" => "epoch_ms"},
      }
      documents = (0..9).map { |i| {"timestamp" => 1_700_000_000_000_i64 + i * 900_000} }

      begin
        client.ml.put_job({:job_id => job_id, :body => job})
        client.ml.open_job({:job_id => job_id})
        client.ml.post_data({:job_id => job_id, :body => documents})
        client.ml.flush_job({:job_id => job_id, :calc_interim => true})

        buckets = client.ml.get_buckets({:job_id => job_id}).as(JSON::Any)
        buckets["buckets"].as_a.should_not be_empty
        client.ml.get_records({:job_id => job_id, :body => {"page" => {"size" => 1}}}).as(JSON::Any)["records"].as_a.should_not be_nil
        client.ml.get_influencers({:job_id => job_id}).as(JSON::Any)["influencers"].as_a.should_not be_nil
        client.ml.get_overall_buckets({:job_id => job_id}).as(JSON::Any)["overall_buckets"].as_a.should_not be_nil
        client.ml.get_categories({:job_id => job_id}).as(JSON::Any)["categories"].as_a.should_not be_nil
      ensure
        client.ml.delete_job({:job_id => job_id, :force => true, :ignore => [403, 404]})
      end
    end
  else
    pending "reads the results of a job (needs a trial or platinum license; set ES_TEST_TRIAL=1)" { }
  end
end
