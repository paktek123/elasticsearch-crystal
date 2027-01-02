require "../../spec_helper"

module Elasticsearch
  module Test
    record TypedAggregationsBook, author : String, pages : Int32 do
      include JSON::Serializable
    end

    class ActionsTypedAggregationsTest
      include Spec

      context "Actions: typed aggregations: " do
        subject = Elasticsearch::Test::Client.new({:host => "localhost", :port => 9250})
        index = "test_typed_aggregations_index"

        Spec.before_each do
          subject.indices.delete({:index => index, :ignore => 404})
          subject.indices.create({:index => index, :body => {"mappings" => {"properties" => {"author" => {"type" => "keyword"}, "pages" => {"type" => "integer"}}}}})
          [{"a", 10}, {"a", 20}, {"b", 5}].each do |(author, pages)|
            subject.index({:index => index, :body => {"author" => author, "pages" => pages}})
          end
          subject.indices.refresh({:index => index})
        end

        Spec.after_each do
          subject.indices.delete({:index => index, :ignore => 404})
        end

        it "reads terms buckets with an avg sub-aggregation" do
          response = subject.search_as(TypedAggregationsBook, {:index => index, :body => {
            "size" => 0,
            "aggs" => {"authors" => {"terms" => {"field" => "author"}, "aggs" => {"pages" => {"avg" => {"field" => "pages"}}}}},
          }})
          buckets = response.agg("authors").buckets
          buckets.map(&.key.as_s).should eq ["a", "b"]
          buckets.map(&.doc_count).should eq [2_i64, 1_i64]
          buckets.map(&.agg("pages").value).should eq [15.0, 5.0]
        end
      end
    end
  end
end
