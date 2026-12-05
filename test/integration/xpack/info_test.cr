require "../../spec_helper"

module Elasticsearch
  module Test
    class XpackInfoTest
      include Spec

      context "Xpack: info: " do
        subject = Elasticsearch::Test::Client.new({:host => "localhost", :port => 9250})

        it "Get xpack info" do
          response = subject.xpack.info.as(JSON::Any)
          response["features"].as_h.should_not be_empty
        end
      end
    end
  end
end
