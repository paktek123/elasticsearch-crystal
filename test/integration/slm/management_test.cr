require "../../spec_helper"

module Elasticsearch
  module Test
    class SLMManagementTest
      include Spec

      context "SLM: Management: " do
        subject = Elasticsearch::Test.client

        it "Get statistics and status" do
          subject.slm.get_stats.as(JSON::Any)["retention_runs"].as_i64.should be >= 0
          subject.slm.get_status.as(JSON::Any)["operation_mode"].as_s.should eq "RUNNING"
        end

        it "Stop and start SLM" do
          begin
            subject.slm.stop.as(JSON::Any)["acknowledged"].as_bool.should be_true

            # Stopping is asynchronous: the mode can be STOPPING for a while.
            mode = ""
            60.times do
              mode = subject.slm.get_status.as(JSON::Any)["operation_mode"].as_s
              break if mode == "STOPPED"
              sleep 500.milliseconds
            end
            mode.should eq "STOPPED"

            subject.slm.start.as(JSON::Any)["acknowledged"].as_bool.should be_true
            subject.slm.get_status.as(JSON::Any)["operation_mode"].as_s.should eq "RUNNING"
          ensure
            subject.slm.start
          end
        end

        it "Execute retention" do
          subject.slm.execute_retention.as(JSON::Any)["acknowledged"].as_bool.should be_true
        end
      end
    end
  end
end
