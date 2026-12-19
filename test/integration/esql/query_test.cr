require "../../spec_helper"

module Elasticsearch
  module Test
    class EsqlQueryTest
      include Spec

      context "Esql: Query: " do
        subject = Elasticsearch::Test::Client.new({:host => "localhost", :port => 9250})

        # ES|QL is GA from 8.11. Only the version decides skipping: an
        # unreachable cluster raises here and fails the run.
        version = subject.info.as(JSON::Any)["version"]["number"].as_s
        major, minor = version.split(".").first(2).map(&.to_i)
        supported = major > 8 || (major == 8 && minor >= 11)

        Spec.before_each do
          if supported
            subject.indices.delete({:index => "esql_test", :ignore => 404})
            subject.indices.create({:index => "esql_test"})
            subject.index({:index => "esql_test", :type => "_doc", :id => "1", :body => {"name" => "a", "n" => 1}})
            subject.index({:index => "esql_test", :type => "_doc", :id => "2", :body => {"name" => "a", "n" => 2}})
            subject.index({:index => "esql_test", :type => "_doc", :id => "3", :body => {"name" => "b", "n" => 5}})
            subject.indices.refresh({:index => "esql_test"})
          end
        end

        Spec.after_each do
          subject.indices.delete({:index => "esql_test", :ignore => 404}) if supported
        end

        if supported
          it "returns columns and values for a STATS query" do
            query = "FROM esql_test | STATS total = SUM(n) BY name | SORT name"
            response = subject.esql.query({:body => {"query" => query}}).as(JSON::Any)
            response["columns"].as_a.map { |c| c["name"].as_s }.should eq ["total", "name"]
            response["values"].as_a.map { |r| {r[0].as_i, r[1].as_s} }.should eq [{3, "a"}, {5, "b"}]
          end

          it "converts the response into hashes" do
            query = "FROM esql_test | STATS total = SUM(n) BY name | SORT name"
            response = subject.esql.query({:body => {"query" => query}}).as(JSON::Any)
            rows = subject.esql.to_hashes(response)
            rows.size.should eq 2
            rows[0]["name"].as_s.should eq "a"
            rows[0]["total"].as_i.should eq 3
          end

          it "returns csv as a raw String" do
            query = "FROM esql_test | STATS total = SUM(n) BY name | SORT name"
            response = subject.esql.query({:format => "csv", :body => {"query" => query}})
            response.should be_a String
            response.as(String).lines.first.should eq "total,name"
          end

          it "applies drop_null_columns" do
            query = "FROM esql_test | EVAL empty = TO_STRING(null) | KEEP name, empty | LIMIT 1"
            response = subject.esql.query({:drop_null_columns => true, :body => {"query" => query}}).as(JSON::Any)
            response["columns"].as_a.map { |c| c["name"].as_s }.should eq ["name"]
          end

          it "uses the delimiter for csv" do
            query = "FROM esql_test | STATS total = SUM(n) BY name | SORT name"
            response = subject.esql.query({:format => "csv", :delimiter => ";", :body => {"query" => query}}).as(String)
            response.lines.first.should eq "total;name"
          end

          it "binds ? placeholders from params" do
            body = {"query" => "FROM esql_test | WHERE name == ? | STATS c = COUNT(*)", "params" => ["a"]}
            response = subject.esql.query({:body => body}).as(JSON::Any)
            response["values"].as_a.first.as_a.first.as_i.should eq 2
          end

          it "reports an invalid query as an error" do
            response = subject.esql.query({:ignore => 400, :body => {"query" => "FROM esql_test | NOT_A_COMMAND"}}).as(JSON::Any)
            response["error"]["type"].as_s.should eq "parsing_exception"
            response["status"].as_i.should eq 400
          end
        else
          pending "ES|QL requires ES >= 8.11 (running #{version})"
        end
      end
    end
  end
end
