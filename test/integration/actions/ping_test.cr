require "../../spec_helper"

module Elasticsearch
  module Test
    class ActionsPingTest
      include Spec

      context "Actions: Ping: " do
        subject = Elasticsearch::Test.client

        it "Ping test" do
          subject.ping
        end
      end
    end
  end
end
