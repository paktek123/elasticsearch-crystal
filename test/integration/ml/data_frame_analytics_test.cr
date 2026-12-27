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

    it "explains, starts and evaluates an outlier detection job" do
      run_id = "es_crystal_test_analytics_run"
      run_source = "es_crystal_test_analytics_run_source"
      run_dest = "es_crystal_test_analytics_run_dest"
      job = {
        "source"          => {"index" => run_source},
        "dest"            => {"index" => run_dest},
        "analysis"        => {"outlier_detection" => {} of String => String},
        "analyzed_fields" => {"excludes" => ["is_outlier"]},
      }

      begin
        (1..10).each do |i|
          outlier = i == 10
          value = outlier ? 1000 : i
          client.index({:index => run_source, :id => i.to_s, :body => {"x" => value, "y" => value, "is_outlier" => outlier}, :refresh => true})
        end

        client.ml.put_data_frame_analytics({:id => run_id, :body => job})
        client.ml.explain_data_frame_analytics({:id => run_id}).as(JSON::Any)["field_selection"].as_a.should_not be_empty
        client.ml.start_data_frame_analytics({:id => run_id}).as(JSON::Any)["acknowledged"].as_bool.should be_true

        deadline = Time.utc + 2.minutes
        loop do
          stats = client.ml.get_data_frame_analytics_stats({:id => run_id}).as(JSON::Any)
          state = stats["data_frame_analytics"][0]["state"].as_s
          break if state == "stopped"
          fail "analytics job failed" if state == "failed"
          fail "analytics job did not stop in time (state: #{state})" if Time.utc > deadline
          sleep 1.second
        end

        client.indices.refresh({:index => run_dest})
        evaluation = client.ml.evaluate_data_frame({:body => {
          "index"      => run_dest,
          "evaluation" => {"outlier_detection" => {"actual_field" => "is_outlier", "predicted_probability_field" => "ml.outlier_score"}},
        }}).as(JSON::Any)
        evaluation["outlier_detection"].as_h.should_not be_empty
        client.ml.delete_data_frame_analytics({:id => run_id}).as(JSON::Any)["acknowledged"].as_bool.should be_true
      ensure
        client.ml.delete_data_frame_analytics({:id => run_id, :force => true, :ignore => [403, 404]})
        client.indices.delete({:index => "#{run_source},#{run_dest}", :ignore_unavailable => true, :ignore => [404]})
      end
    end

    it "previews a job by body and by ID, then starts and stops it" do
      stop_id = "es_crystal_test_analytics_stop"
      stop_source = "es_crystal_test_analytics_stop_source"
      stop_dest = "es_crystal_test_analytics_stop_dest"
      job = {
        "source"   => {"index" => stop_source},
        "dest"     => {"index" => stop_dest},
        "analysis" => {"outlier_detection" => {} of String => String},
      }

      begin
        (1..5).each { |i| client.index({:index => stop_source, :id => i.to_s, :body => {"x" => i, "y" => i}, :refresh => true}) }

        preview = client.ml.preview_data_frame_analytics({:body => {"config" => job}}).as(JSON::Any)
        preview["feature_values"].as_a.should_not be_empty

        client.ml.put_data_frame_analytics({:id => stop_id, :body => job})
        preview = client.ml.preview_data_frame_analytics({:id => stop_id}).as(JSON::Any)
        preview["feature_values"].as_a.should_not be_empty

        client.ml.start_data_frame_analytics({:id => stop_id})
        client.ml.stop_data_frame_analytics({:id => stop_id, :timeout => "1m"}).as(JSON::Any)["stopped"].as_bool.should be_true
        stats = client.ml.get_data_frame_analytics_stats({:id => stop_id}).as(JSON::Any)
        stats["data_frame_analytics"][0]["state"].as_s.should eq "stopped"
      ensure
        client.ml.delete_data_frame_analytics({:id => stop_id, :force => true, :ignore => [403, 404]})
        client.indices.delete({:index => "#{stop_source},#{stop_dest}", :ignore_unavailable => true, :ignore => [404]})
      end
    end
  else
    pending "previews a job by body and by ID, then starts and stops it (needs a trial or paid license; set ES_TEST_TRIAL=1)" { }
    pending "explains, starts and evaluates an outlier detection job (needs a trial or paid license; set ES_TEST_TRIAL=1)" { }
    pending "puts, gets, updates and deletes an outlier detection job (needs a trial or paid license; set ES_TEST_TRIAL=1)" { }
  end
end
