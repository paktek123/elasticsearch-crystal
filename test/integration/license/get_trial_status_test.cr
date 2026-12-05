require "../../spec_helper"

module Elasticsearch
  module Test
    class LicenseGetTrialStatusTest
      include Spec

      context "License: get_trial_status: " do
        subject = Elasticsearch::Test::Client.new({:host => "localhost", :port => 9250})

        it "Get trial license status" do
          response = subject.license.get_trial_status.as(JSON::Any)
          response["eligible_to_start_trial"].as_bool?.should_not be_nil
        end
      end
    end
  end
end
