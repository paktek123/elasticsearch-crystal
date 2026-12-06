require "../../spec_helper"

module Elasticsearch
  module Test
    class FeaturesGetFeaturesTest
      include Spec

      context "Features: Get Features: " do
        subject = Elasticsearch::Test::Client.new({:host => "localhost", :port => 9250})

        it "lists features" do
          subject.features.get_features.should match /features/
        end
      end
    end
  end
end
