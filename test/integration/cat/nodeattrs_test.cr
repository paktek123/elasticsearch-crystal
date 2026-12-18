require "../../spec_helper"

module Elasticsearch
  module Test
    class CatNodeAttrsTest
      include Spec

      context "Cat: NodeAttrs: " do
        subject = Elasticsearch::Test.client

        it "help" do
          subject.cat.nodeattrs({:help => true}).as(String).should match /node/
        end

        it "check attrs are not empty with columns" do
          subject.cat.nodeattrs({:v => true}).as(String).should match /^node/
        end
      end
    end
  end
end
