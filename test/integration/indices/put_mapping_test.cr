require "../../spec_helper"

module Elasticsearch
  module Test
    class IndicesPutMappingTest
      include Spec

      context "Indices: Put Mapping: " do
        subject = Elasticsearch::Test.client

        Spec.after_each do
          subject.indices.delete({:index => "test", :ignore => 404})
        end

        it "put a mapping" do
          subject.indices.create({:index => "test"})
          subject.indices.put_mapping({:index => "test", :body => {"properties" => {"title" => {"type" => "text"}}}})
        end
      end
    end
  end
end
