require "../../spec_helper"

module Elasticsearch
  module Test
    class LicenseGetTest
      include Spec

      context "License: get: " do
        subject = Elasticsearch::Test::Client.new({:host => "localhost", :port => 9250})

        it "Get the license" do
          response = subject.license.get.as(JSON::Any)
          response["license"]["status"].as_s.should_not be_empty
        end
      end
    end
  end
end
