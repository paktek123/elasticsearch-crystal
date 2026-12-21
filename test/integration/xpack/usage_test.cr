require "../../spec_helper"

module Elasticsearch
  module Test
    class XpackUsageTest
      include Spec

      context "Xpack: usage: " do
        subject = Elasticsearch::Test.client

        it "Get xpack usage" do
          response = subject.xpack.usage.as(JSON::Any)
          response.as_h.should_not be_empty
        end
      end
    end
  end
end
