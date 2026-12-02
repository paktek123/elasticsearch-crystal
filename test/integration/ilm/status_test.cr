require "../../spec_helper"

module Elasticsearch
  module Test
    class ILMStatusTest
      include Spec

      context "ILM: Status: " do
        subject = Elasticsearch::Test::Client.new({:host => "localhost", :port => 9250})

        it "Get status, stop and start" do
          subject.ilm.get_status
          subject.ilm.stop
          subject.ilm.start
        end
      end
    end
  end
end
