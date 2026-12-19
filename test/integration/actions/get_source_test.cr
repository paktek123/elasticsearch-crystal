require "../../spec_helper"

module Elasticsearch
  module Test
    class ActionGetSourceDocumentTest
      include Spec

      context "Action: Get Source Document: " do
        subject = Elasticsearch::Test.client

        Spec.after_each do
          subject.indices.delete({:index => "test_index", :ignore => 404})
        end

        it "should get a source document" do
          subject.indices.create({:index => "test_index"})
          subject.create({:index => "test_index",
                          :type  => "_doc",
                          :id    => "1",
                          :body  => {
                            "title" => "Test 1",
                            "tags"  => ["y", "z"],
                          }})
          subject.get_source({:index => "test_index", :type => "_doc", :id => "1"})
        end
      end
    end
  end
end
