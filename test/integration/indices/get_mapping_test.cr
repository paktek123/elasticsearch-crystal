require "../../spec_helper"

module Elasticsearch
  module Test
    class IndicesGetMappingTest
      include Spec

      context "Indices: Get Mapping: " do
        subject = Elasticsearch::Test.client

        Spec.after_each do
          subject.indices.delete({:index => "test", :ignore => 404})
        end

        it "delete a mapping" do
          subject.indices.create({:index => "test"})
          subject.indices.get_mapping({:index => "test"})
        end
      end
    end
  end
end
