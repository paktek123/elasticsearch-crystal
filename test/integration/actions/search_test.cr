require "../../spec_helper"

module Elasticsearch
  module Test
    class ActionSearchDocumentTest
      include Spec

      context "Action: Search Document: " do
        subject = Elasticsearch::Test.client

        Spec.after_each do
          subject.indices.delete({:index => "test_index", :ignore => 404})
        end

        it "should search a document" do
          subject.indices.create({:index => "test_index"})
          subject.create({:index => "test_index",
                          :type  => "_doc",
                          :id    => "1",
                          :body  => {
                            "title" => "Test 1",
                            "tags"  => ["y", "z"],
                          }})
          subject.search({:index => "test_index", :q => "title:Test 1"})
        end
      end
    end
  end
end
