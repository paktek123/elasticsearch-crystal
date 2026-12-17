require "../../spec_helper"

module Elasticsearch
  module Test
    class ActionVectorSearchTest
      include Spec

      context "Action: Vector search: " do
        subject = Elasticsearch::Test::Client.new({:host => "localhost", :port => 9250})

        before_each do
          subject.indices.delete({:index => "test_vectors"})
          subject.indices.create({:index => "test_vectors", :body => {
            "mappings" => {
              "properties" => {
                "vec" => {"type" => "dense_vector", "dims" => 3, "index" => true, "similarity" => "cosine"},
              },
            },
          }})
          # `:type => "_doc"` is needed until #13 removes the mandatory type segment from `index`.
          # The PUT request path does not send query params, so refresh explicitly instead of `refresh: true`.
          {"1" => [1.0, 0.0, 0.0], "2" => [0.0, 1.0, 0.0], "3" => [0.0, 0.0, 1.0]}.each do |id, vec|
            subject.index({:index => "test_vectors", :type => "_doc", :id => id, :body => {"vec" => vec}})
          end
          subject.indices.refresh({:index => "test_vectors"})
        end

        after_each do
          subject.indices.delete({:index => "test_vectors"})
        end

        it "should return the nearest document for a top-level knn search (ES >= 8.4)" do
          parts = subject.info.as(JSON::Any)["version"]["number"].as_s.split('.').map(&.to_i)
          # No version-gate helper exists in the test suite, so the check is inline: pass trivially on older servers.
          next if parts[0] < 8 || (parts[0] == 8 && parts[1] < 4)

          result = subject.search({:index => "test_vectors", :body => {
            "knn" => {"field" => "vec", "query_vector" => [0.1, 0.9, 0.0], "k" => 1, "num_candidates" => 3},
          }}).as(JSON::Any)
          result["hits"]["hits"][0]["_id"].as_s.should eq("2")
        end

        it "should return the nearest document for a retriever.knn search (ES >= 8.16)" do
          parts = subject.info.as(JSON::Any)["version"]["number"].as_s.split('.').map(&.to_i)
          # No version-gate helper exists in the test suite, so the check is inline: pass trivially on older servers.
          next if parts[0] < 8 || (parts[0] == 8 && parts[1] < 16)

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
