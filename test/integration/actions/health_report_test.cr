require "../../spec_helper"

module Elasticsearch
  module Test
    class ActionsHealthReportTest
      include Spec

      context "Actions: Health Report: " do
        subject = Elasticsearch::Test::Client.new({:host => "localhost", :port => 9250})

        # health_report requires Elasticsearch 8.7+; the examples are pending on older nodes
        if Elasticsearch::Test.es_version_at_least?(subject, 8, 7)
          it "gets the full health report" do
            response = JSON.parse(subject.health_report.to_s)
            response["status"]?.should_not be_nil
            response["indicators"]["disk"]?.should_not be_nil
          end

          it "gets a single feature" do
            response = JSON.parse(subject.health_report({:feature => "disk", :verbose => false, :size => 10}).to_s)
            response["indicators"]["disk"]?.should_not be_nil
          end
        else
          pending "gets the full health report (needs Elasticsearch 8.7+)" { }
          pending "gets a single feature (needs Elasticsearch 8.7+)" { }
        end
      end
    end
  end
end
