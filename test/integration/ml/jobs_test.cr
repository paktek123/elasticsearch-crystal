require "../../spec_helper"

describe "ML: anomaly detection jobs" do
  client = Elasticsearch::Test.client
  job_id = "es_crystal_test_job"

  # Anomaly detection is not covered by the basic license, so this only runs against a
  # cluster that is known to have a trial or platinum license.
  if ENV["ES_TEST_TRIAL"]? == "1"
    it "puts, gets, updates and deletes a job" do
      job = {
        "analysis_config"  => {"bucket_span" => "15m", "detectors" => [{"function" => "count"}]},
        "data_description" => {"time_field" => "timestamp"},
      }

      begin
        client.ml.put_job({:job_id => job_id, :body => job}).as(JSON::Any)["job_id"].as_s.should eq job_id
        client.ml.get_jobs({:job_id => job_id}).as(JSON::Any)["jobs"][0]["job_id"].as_s.should eq job_id
        client.ml.get_job_stats({:job_id => job_id}).as(JSON::Any)["jobs"][0]["job_id"].as_s.should eq job_id
        updated = client.ml.update_job({:job_id => job_id, :body => {"description" => "updated"}}).as(JSON::Any)
        updated["description"].as_s.should eq "updated"
        client.ml.info.as(JSON::Any)["limits"].as_h.should_not be_nil
        client.ml.delete_job({:job_id => job_id}).as(JSON::Any)["acknowledged"].as_bool.should be_true
      ensure
        client.ml.delete_job({:job_id => job_id, :force => true, :ignore => [403, 404]})
      end
    end

    it "opens a job, posts documents, flushes, closes and resets it" do
      operations_job_id = "es_crystal_test_job_operations"
      job = {
        "analysis_config"  => {"bucket_span" => "15m", "detectors" => [{"function" => "count"}]},
        "data_description" => {"time_field" => "timestamp", "time_format" => "epoch_ms"},
      }
      documents = (0..2).map { |i| {"timestamp" => 1_700_000_000_000_i64 + i * 900_000} }

      begin
        client.ml.put_job({:job_id => operations_job_id, :body => job})
        client.ml.open_job({:job_id => operations_job_id}).as(JSON::Any)["opened"].as_bool.should be_true
        posted = client.ml.post_data({:job_id => operations_job_id, :body => documents}).as(JSON::Any)
        posted["processed_record_count"].as_i.should eq 3
        client.ml.flush_job({:job_id => operations_job_id}).as(JSON::Any)["flushed"].as_bool.should be_true
        client.ml.close_job({:job_id => operations_job_id}).as(JSON::Any)["closed"].as_bool.should be_true
        client.ml.reset_job({:job_id => operations_job_id}).as(JSON::Any)["acknowledged"].as_bool.should be_true
      ensure
        client.ml.delete_job({:job_id => operations_job_id, :force => true, :ignore => [403, 404]})
      end
    end

    it "estimates the model memory of a job" do
      estimate = client.ml.estimate_model_memory({:body => {
        "analysis_config"     => {"bucket_span" => "15m", "detectors" => [{"function" => "count", "by_field_name" => "host"}]},
        "overall_cardinality" => {"host" => 10},
      }}).as(JSON::Any)
      estimate["model_memory_estimate"].as_s.should_not be_empty
    end

    it "turns upgrade mode on and off" do
      begin
        client.ml.set_upgrade_mode({:enabled => true, :timeout => "1m"}).as(JSON::Any)["acknowledged"].as_bool.should be_true
        client.ml.info.as(JSON::Any)["upgrade_mode"].as_bool.should be_true
      ensure
        client.ml.set_upgrade_mode({:enabled => false, :timeout => "1m"})
      end
      client.ml.info.as(JSON::Any)["upgrade_mode"].as_bool.should be_false
    end

    it "forecasts a job, deletes the forecast and deletes the job's expired data" do
      forecast_job_id = "es_crystal_test_job_forecast"
      job = {
        "analysis_config"  => {"bucket_span" => "15m", "detectors" => [{"function" => "count"}]},
        "data_description" => {"time_field" => "timestamp", "time_format" => "epoch_ms"},
      }
      documents = (0...200).map { |i| {"timestamp" => 1_700_000_000_000_i64 + i * 900_000} }

      begin
        client.ml.put_job({:job_id => forecast_job_id, :body => job})
        client.ml.open_job({:job_id => forecast_job_id})
        client.ml.post_data({:job_id => forecast_job_id, :body => documents})
        client.ml.flush_job({:job_id => forecast_job_id})

        forecast = client.ml.forecast({:job_id => forecast_job_id, :duration => "1h"}).as(JSON::Any)
        forecast_id = forecast["forecast_id"].as_s

        # Only a finished (or failed) forecast can be deleted.
        deadline = Time.utc + 1.minute
        loop do
          stats = client.ml.get_job_stats({:job_id => forecast_job_id}).as(JSON::Any)
          break if stats["jobs"][0]["forecasts_stats"].dig?("status", "finished")
          fail "forecast did not finish in time" if Time.utc > deadline
          sleep 1.second
        end

        deleted = client.ml.delete_forecast({:job_id => forecast_job_id, :forecast_id => [forecast_id]}).as(JSON::Any)
        deleted["acknowledged"].as_bool.should be_true

        expired = client.ml.delete_expired_data({:job_id => forecast_job_id, :timeout => "1m"}).as(JSON::Any)
        expired["deleted"].as_bool.should be_true
      ensure
        client.ml.delete_job({:job_id => forecast_job_id, :force => true, :ignore => [403, 404]})
      end
    end
  else
    pending "estimates the model memory of a job (needs a trial or platinum license; set ES_TEST_TRIAL=1)" { }
    pending "turns upgrade mode on and off (needs a trial or platinum license; set ES_TEST_TRIAL=1)" { }
    pending "forecasts a job, deletes the forecast and deletes the job's expired data (needs a trial or platinum license; set ES_TEST_TRIAL=1)" { }
    pending "opens, feeds, flushes, closes and resets a job (needs a trial or platinum license; set ES_TEST_TRIAL=1)" { }
    pending "puts, gets, updates and deletes a job (needs a trial or platinum license; set ES_TEST_TRIAL=1)" { }
  end
end
