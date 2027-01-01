require "../../spec_helper"

module Elasticsearch
  module Test
    class ActionVectorSearchTest
      include Spec

      context "Action: Vector search: " do
        subject = Elasticsearch::Test.client

        # Local setup: a global before_each would run for every spec in the actions directory.
        setup = -> {
          subject.indices.create({:index => "test_vectors", :body => {
            "mappings" => {
              "properties" => {
                "vec" => {"type" => "dense_vector", "dims" => 3, "index" => true, "similarity" => "cosine"},
              },
            },
          }})
          {"1" => [1.0, 0.0, 0.0], "2" => [0.0, 1.0, 0.0], "3" => [0.0, 0.0, 1.0]}.each do |id, vec|
            subject.index({:index => "test_vectors", :id => id, :refresh => "true", :body => {"vec" => vec}})
          end
        }

        it "should return the nearest document for a top-level knn search (ES >= 8.4)" do
          skip_unless_es(">= 8.4")
          setup.call

          result = subject.search({:index => "test_vectors", :body => {
            "knn" => {"field" => "vec", "query_vector" => [0.1, 0.9, 0.0], "k" => 1, "num_candidates" => 3},
          }}).as(JSON::Any)
          result["hits"]["hits"][0]["_id"].as_s.should eq("2")
        end

        it "should return the nearest document for a retriever.knn search (ES >= 8.16)" do
          skip_unless_es(">= 8.16")
          setup.call

          result = subject.search({:index => "test_vectors", :body => {
            "retriever" => {
              "knn" => {"field" => "vec", "query_vector" => [0.9, 0.1, 0.0], "k" => 1, "num_candidates" => 3},
            },
          }}).as(JSON::Any)
          result["hits"]["hits"][0]["_id"].as_s.should eq("1")
        end

        it "should return the same hits for a base64 query vector as for an Array (ES >= 9.4)" do
          skip_unless_es(">= 9.4")
          setup.call

          vector = [0.1, 0.9, 0.0]
          hits = [vector, Elasticsearch::Helpers.pack_dense_vector(vector)].map do |query_vector|
            body = Elasticsearch::DSL::Search.new.knn("vec", query_vector, k: 3, num_candidates: 3)
            result = subject.search({:index => "test_vectors", :body => body}).as(JSON::Any)
            result["hits"]["hits"].as_a.map { |hit| {hit["_id"].as_s, hit["_score"].as_f} }
          end
          hits[0].map(&.first).should eq(["2", "1", "3"])
          hits[1].should eq(hits[0])
        end
      end
    end
  end
end
