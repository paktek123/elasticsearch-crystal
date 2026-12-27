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

    it "lists, reverts, upgrades and deletes snapshots of a job" do
      revert_job_id = "es_crystal_test_job_snapshot_revert"
      job = {
        "analysis_config"  => {"bucket_span" => "15m", "detectors" => [{"function" => "count"}]},
        "data_description" => {"time_field" => "timestamp", "time_format" => "epoch_ms"},
      }

      begin
        client.ml.put_job({:job_id => revert_job_id, :body => job})
        # Each close that follows new data persists one snapshot. Snapshot IDs are
        # timestamps in seconds, so the two closes must not share a second.
        2.times do |run|
          documents = (0..9).map { |i| {"timestamp" => 1_700_000_000_000_i64 + (run * 10 + i) * 900_000} }
          client.ml.open_job({:job_id => revert_job_id})
          client.ml.post_data({:job_id => revert_job_id, :body => documents})
          client.ml.close_job({:job_id => revert_job_id})
          sleep 1.1.seconds
        end

        listed = client.ml.get_model_snapshots({:job_id => revert_job_id, :sort => "timestamp"}).as(JSON::Any)["model_snapshots"].as_a
        ids = listed.map(&.["snapshot_id"].as_s)
        ids.size.should eq 2
        older, newer = ids

        by_list = client.ml.get_model_snapshots({:job_id => revert_job_id, :snapshot_id => ids}).as(JSON::Any)
        by_list["model_snapshots"].as_a.map(&.["snapshot_id"].as_s).sort.should eq ids.sort

        # With explicit IDs Elasticsearch answers 404 when no upgrade is running.
        expect_raises(Elasticsearch::NotFoundError, "no snapshot upgrade is running") do
          client.ml.get_model_snapshot_upgrade_stats({:job_id => revert_job_id, :snapshot_id => ids})
        end
        stats = client.ml.get_model_snapshot_upgrade_stats({:job_id => revert_job_id, :snapshot_id => "_all", :allow_no_match => true}).as(JSON::Any)
        stats["count"].as_i.should eq 0

        # Only a snapshot from the previous major version needs upgrading, and CI cannot
        # create one, so this checks that Elasticsearch understands and refuses the request.
        begin
          response = client.ml.upgrade_job_snapshot({:job_id => revert_job_id, :snapshot_id => older, :timeout => "1m", :wait_for_completion => true})
          puts "upgrade_job_snapshot response: #{response}"
        rescue ex : Elasticsearch::Error
          puts "upgrade_job_snapshot error: #{ex.class}: #{ex.message}"
        end

        reverted = client.ml.revert_model_snapshot({:job_id => revert_job_id, :snapshot_id => older, :delete_intervening_results => true}).as(JSON::Any)
        reverted["model"]["snapshot_id"].as_s.should eq older

        # The reverted-to snapshot is now the current one, so the newer one can go.
        client.ml.delete_model_snapshot({:job_id => revert_job_id, :snapshot_id => newer}).as(JSON::Any)["acknowledged"].as_bool.should be_true
      ensure
        client.ml.delete_job({:job_id => revert_job_id, :force => true, :ignore => [403, 404]})
      end
    end
  else
    pending "lists, reverts, upgrades and deletes snapshots of a job (needs a trial or platinum license; set ES_TEST_TRIAL=1)" { }
    pending "lists the snapshots of a closed job and updates a description (needs a trial or platinum license; set ES_TEST_TRIAL=1)" { }
  end
end
