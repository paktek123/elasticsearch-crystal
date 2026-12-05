require "../../spec_helper"

module Elasticsearch
  module Test
    class LicenseGetBasicStatusTest
      include Spec

      context "License: get_basic_status: " do
        subject = Elasticsearch::Test::Client.new({:host => "localhost", :port => 9250})

        it "Get basic license status" do
          response = subject.license.get_basic_status.as(JSON::Any)
          response["eligible_to_start_basic"].as_bool?.should_not be_nil
        end
      end
    end
  end
end
