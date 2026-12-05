require "../../spec_helper"

module Elasticsearch
  module Test
    class XpackUsageTest
      include Spec

      context "Xpack: usage: " do
        subject = Elasticsearch::Test::Client.new({:host => "localhost", :port => 9250})

        it "Get xpack usage" do
          response = subject.xpack.usage.as(JSON::Any)
          response.as_h.should_not be_empty
        end
      end
    end
  end
end
