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
          # `:type => "_doc"` is needed until #13 removes the mandatory type segment from `index`.
          {"1" => [1.0, 0.0, 0.0], "2" => [0.0, 1.0, 0.0], "3" => [0.0, 0.0, 1.0]}.each do |id, vec|
            subject.index({:index => "test_vectors", :type => "_doc", :id => id, :refresh => "true", :body => {"vec" => vec}})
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
      end
    end
  end
end
