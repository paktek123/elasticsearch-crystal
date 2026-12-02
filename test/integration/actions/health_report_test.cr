require "../../spec_helper"

module Elasticsearch
  module Test
    class ActionsHealthReportTest
      include Spec

      context "Actions: Health Report: " do
        subject = Elasticsearch::Test::Client.new({:host => "localhost", :port => 9250})

        # health_report requires Elasticsearch 8.7+; run against an 8.7+/9.x node only
        it "gets the full health report" do
          subject.health_report
        end

        it "gets a single feature" do
          subject.health_report({:feature => "disk", :verbose => false, :size => 10})
        end
      end
    end
  end
end
