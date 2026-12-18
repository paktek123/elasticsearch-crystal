require "../../spec_helper"

module Elasticsearch
  module Test
    class ActionExplainDocumentTest
      include Spec

      context "Action: Explain Document: " do
        subject = Elasticsearch::Test.client

        Spec.after_each do
          subject.indices.delete({:index => "test_index", :ignore => 404})
        end

        it "explain a Document" do
          subject.indices.create({:index => "test_index"})
          subject.create({:index => "test_index",
                          :type  => "_doc",
                          :id    => "1",
                          :body  => {
                            "title" => "Test 1",
                            "tags"  => ["y", "z"],
                          }})
          subject.explain({:index => "test_index", :type => "_doc", :id => "1"})
        end
      end
    end
  end
end
