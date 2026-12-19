require "../../spec_helper"

module Elasticsearch
  module Test
    class FeaturesGetFeaturesTest
      include Spec

      context "Features: Get Features: " do
        subject = Elasticsearch::Test.client

        it "lists features" do
          subject.features.get_features.to_json.should contain("features")
        end
      end
    end
  end
end
