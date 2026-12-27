require "../../spec_helper"

module Elasticsearch
  module Test
    class ActionCreateDocumentTest
      include Spec

      context "Action: Create Document: " do
        subject = Elasticsearch::Test.client

        Spec.after_each do
          subject.indices.delete({:index => "test_index", :ignore => 404})
        end

        it "should create a document" do
          subject.indices.create({:index => "test_index"})
          subject.create({:index => "test_index",
                          :type  => "_doc",
                          :id    => "1",
                          :body  => {
                            "title" => "Test 1",
                            "tags"  => ["y", "z"],
                          }})
        end

        it "should raise a conflict when the document already exists" do
          args = {:index => "test_index", :id => "1", :body => {"title" => "Test"}}
          subject.create(args)
          expect_raises(Elasticsearch::ConflictError) { subject.create(args) }
        end
      end
    end
  end
end
