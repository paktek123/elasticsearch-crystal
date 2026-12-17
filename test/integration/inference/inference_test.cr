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

        # The transport does not raise on 4xx: it returns the error body.
        it "Returns 404 for a missing endpoint" do
          result = subject.inference.get({:task_type => "sparse_embedding", :inference_id => "does-not-exist"}).as(JSON::Any)
          result["status"].as_i.should eq 404
          result["error"]["type"].as_s.should eq "resource_not_found_exception"
          result = subject.inference.delete({:task_type => "sparse_embedding", :inference_id => "does-not-exist", :dry_run => true}).as(JSON::Any)
          result["status"].as_i.should eq 404
        end

        it "Gets the preconfigured ELSER endpoint" do
          result = subject.inference.get({:task_type => "sparse_embedding"}).as(JSON::Any)
          ids = result["endpoints"].as_a.map { |e| e["inference_id"].as_s }
          # Skip when the cluster has no ML / no preconfigured endpoint.
          if ids.includes?(".elser-2-elasticsearch")
            subject.inference.get({:task_type => "sparse_embedding", :inference_id => ".elser-2-elasticsearch"}).as(JSON::Any)["endpoints"][0]["inference_id"].as_s.should eq ".elser-2-elasticsearch"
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
