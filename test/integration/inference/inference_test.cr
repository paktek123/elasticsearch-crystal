require "../../spec_helper"

module Elasticsearch
  module Test
    class InferenceTest
      include Spec

      context "Inference: " do
        subject = Elasticsearch::Test::Client.new({:host => "localhost", :port => 9250})

        # Requires an ES 8.x/9.x cluster with ML; get/delete round-trip only.
        it "Lists inference endpoints" do
          subject.inference.get
        end

        it "Gets and deletes a missing endpoint" do
          expect_raises(Exception) do
            subject.inference.get({:task_type => "sparse_embedding", :inference_id => "does-not-exist"})
          end
          expect_raises(Exception) do
            subject.inference.delete({:task_type => "sparse_embedding", :inference_id => "does-not-exist", :dry_run => "true"})
          end
        end

        it "Requires inference_id" do
          expect_raises(ArgumentError) { subject.inference.put({:timeout => "1s", :body => {"service" => "elser"}}) }
          expect_raises(ArgumentError) { subject.inference.rerank({:timeout => "1s", :body => {"input" => "a"}}) }
        end
      end
    end
  end
end
