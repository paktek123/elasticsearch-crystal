require "../../spec_helper"

module Elasticsearch
  module Test
    class ILMStatusTest
      include Spec

      context "ILM: Status: " do
        subject = Elasticsearch::Test::Client.new({:host => "localhost", :port => 9250})

        Spec.after_each do
          subject.ilm.start
        end

        it "Get status, stop and start" do
          ["RUNNING", "STOPPING", "STOPPED"].should contain(subject.ilm.get_status.as(JSON::Any)["operation_mode"].as_s)

          subject.ilm.stop.as(JSON::Any)["acknowledged"].as_bool.should be_true
          subject.ilm.get_status.as(JSON::Any)["operation_mode"].as_s.should_not eq "RUNNING"

          subject.ilm.start.as(JSON::Any)["acknowledged"].as_bool.should be_true
        end
      end
    end
  end
end
