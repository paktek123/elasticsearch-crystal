require "../../spec_helper"

describe "ML: model snapshots" do
  client = Elasticsearch::Test.client
  job_id = "es_crystal_test_job_snapshots"

  # Anomaly detection is not covered by the basic license, so this only runs against a
  # cluster that is known to have a trial or platinum license.
  if ENV["ES_TEST_TRIAL"]? == "1"
    it "lists the snapshots of a closed job and updates a description" do
      job = {
        "analysis_config"  => {"bucket_span" => "15m", "detectors" => [{"function" => "count"}]},
        "data_description" => {"time_field" => "timestamp", "time_format" => "epoch_ms"},
      }
      documents = (0..9).map { |i| {"timestamp" => 1_700_000_000_000_i64 + i * 900_000} }

      begin
        client.ml.put_job({:job_id => job_id, :body => job})
        client.ml.open_job({:job_id => job_id})
        client.ml.post_data({:job_id => job_id, :body => documents})
        client.ml.close_job({:job_id => job_id})

        snapshots = client.ml.get_model_snapshots({:job_id => job_id}).as(JSON::Any)["model_snapshots"].as_a
        snapshots.should_not be_empty
        snapshot_id = snapshots[0]["snapshot_id"].as_s
        updated = client.ml.update_model_snapshot({:job_id => job_id, :snapshot_id => snapshot_id, :body => {"description" => "updated"}}).as(JSON::Any)
        updated["model"]["description"].as_s.should eq "updated"
      ensure
        client.ml.delete_job({:job_id => job_id, :force => true, :ignore => [403, 404]})
      end
    end
  else
    pending "lists the snapshots of a closed job and updates a description (needs a trial or platinum license; set ES_TEST_TRIAL=1)" { }
  end
end
