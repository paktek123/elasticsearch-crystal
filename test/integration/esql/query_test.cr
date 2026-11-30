require "../../spec_helper"

module Elasticsearch
  module Test
    class EsqlQueryTest
      include Spec

      context "Esql: Query: " do
        subject = Elasticsearch::Test::Client.new({:host => "localhost", :port => 9250})

        # ES|QL is GA from 8.11
        supported = begin
          version = subject.info.as(JSON::Any)["version"]["number"].as_s
          major, minor = version.split(".").first(2).map(&.to_i)
          major > 8 || (major == 8 && minor >= 11)
        rescue
          false
        end

        Spec.before_each do
          if supported
            subject.indices.delete({:index => "esql_test"})
            subject.indices.create({:index => "esql_test"})
            subject.index({:index => "esql_test", :id => "1", :body => {"name" => "a", "n" => 1}})
            subject.index({:index => "esql_test", :id => "2", :body => {"name" => "a", "n" => 2}})
            subject.index({:index => "esql_test", :id => "3", :body => {"name" => "b", "n" => 5}})
            subject.indices.refresh({:index => "esql_test"})
          end
        end

        Spec.after_each do
          subject.indices.delete({:index => "esql_test"}) if supported
        end

        it "returns columns and values for a STATS query" do
          next unless supported
          query = "FROM esql_test | STATS total = SUM(n) BY name | SORT name"
          response = subject.esql.query({:body => {"query" => query}}).as(JSON::Any)
          response["columns"].as_a.map { |c| c["name"].as_s }.should eq ["total", "name"]
          response["values"].as_a.map { |r| {r[0].as_i, r[1].as_s} }.should eq [{3, "a"}, {5, "b"}]
        end

        it "converts the response into hashes" do
          next unless supported
          query = "FROM esql_test | STATS total = SUM(n) BY name | SORT name"
          response = subject.esql.query({:body => {"query" => query}}).as(JSON::Any)
          rows = subject.esql.to_hashes(response)
          rows.size.should eq 2
          rows[0]["name"].as_s.should eq "a"
          rows[0]["total"].as_i.should eq 3
        end

        it "returns csv as a raw String" do
          next unless supported
          query = "FROM esql_test | STATS total = SUM(n) BY name | SORT name"
          response = subject.esql.query({:format => "csv", :body => {"query" => query}})
          response.should be_a String
          response.as(String).lines.first.should eq "total,name"
        end
      end
    end
  end
end
