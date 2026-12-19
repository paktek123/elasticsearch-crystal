require "../../spec_helper"

module Elasticsearch
  module Test
    class ActionUpdateByQueryDocumentTest
      include Spec

      context "Action: Update Document By Query: " do
        subject = Elasticsearch::Test.client

        Spec.after_each do
          subject.indices.delete({:index => "test_index", :ignore => 404})
        end

        it "should update a document by query" do
          subject.indices.create({:index => "test_index"})
          subject.create({:index => "test_index",
                          :type  => "_doc",
                          :id    => "1",
                          :body  => {
                            "title" => "Test 1",
                            "tags"  => ["y", "z"],
                          }})
          subject.update_by_query({:index => "test_index"})
        end
      end
    end
  end
end
