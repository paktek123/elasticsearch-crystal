require "../../spec_helper"

module Elasticsearch
  module Test
    record TypedReadBook, title : String do
      include JSON::Serializable
    end

    class ActionsTypedReadResponsesTest
      include Spec

      context "Actions: typed read responses: " do
        subject = Elasticsearch::Test::Client.new({:host => "localhost", :port => 9250})
        index = "test_typed_read_index"

        Spec.before_each do
          subject.indices.delete({:index => index, :ignore => 404})
          subject.indices.create({:index => index, :body => {"mappings" => {"properties" => {"title" => {"type" => "keyword"}}}}})
          (1..2).each do |i|
            subject.index({:index => index, :type => "_doc", :id => i.to_s, :body => {"title" => "Test #{i}"}})
          end
          subject.indices.refresh({:index => index})
        end

        Spec.after_each do
          subject.indices.delete({:index => index, :ignore => 404})
        end

        it "parses msearch results, including a failed item" do
          response = subject.msearch_as(TypedReadBook, {:body => [
            {"index" => index}, {"size" => 2},
            {"index" => "test_typed_read_missing"}, {"size" => 1},
          ]})
          response.responses[0].as(Elasticsearch::Types::SearchResponse(TypedReadBook)).hits.hits.size.should eq 2
          response.responses[1].as(Elasticsearch::Types::MsearchError).error.type.should eq "index_not_found_exception"
        end

        it "parses a scroll page" do
          first = subject.search_as(TypedReadBook, {:index => index, :scroll => "1m", :size => "1"})
          page = subject.scroll_as(TypedReadBook, {:scroll_id => first.scroll_id.not_nil!, :scroll => "1m"})
          page.hits.hits.size.should eq 1
          subject.clear_scroll({:body => {"scroll_id" => [page.scroll_id.not_nil!]}})
        end

        it "parses field capabilities" do
          response = subject.field_caps_as({:index => index, :fields => "title"})
          response.indices.should eq [index]
          response.fields["title"]["keyword"].aggregatable.should be_true
        end

        it "parses an ES|QL result" do
          response = subject.esql.query_as({:query => "FROM #{index} | KEEP title | SORT title"})
          response.columns.map(&.name).should eq ["title"]
          response.values.map(&.first.as_s).should eq ["Test 1", "Test 2"]
        end
      end
    end
  end
end
