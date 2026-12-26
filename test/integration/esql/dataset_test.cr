require "../../spec_helper"

module Elasticsearch
  module Test
    class EsqlDatasetTest
      include Spec

      context "Esql: Datasets and data sources: " do
        subject = Elasticsearch::Test.client

        it "puts, gets and deletes a data source and a dataset" do
          skip_unless_es(">= 9.5")
          # Anonymous access stores no secrets, and neither request reads from S3.
          source = {"type" => "s3", "settings" => {"region" => "us-east-1", "auth" => "anonymous"}}
          begin
            put = subject.esql.put_data_source({:name => "esql_test_source", :body => source}).as(JSON::Any)
          rescue ex : Elasticsearch::BadRequestError | Elasticsearch::AuthorizationError
            # Only a cluster without the feature or its licence is pending.
            raise ex unless ex.message.to_s.matches?(/license|no handler found/i)
            pending!("ES|QL data sources are not available on this cluster")
          end

          begin
            put["acknowledged"].as_bool.should be_true
            dataset = {"data_source" => "esql_test_source", "resource" => "s3://esql-test/*.parquet"}
            subject.esql.put_dataset({:name => "esql_test_dataset", :body => dataset}).as(JSON::Any)["acknowledged"].as_bool.should be_true

            sources = subject.esql.get_data_source({:name => "esql_test_source"}).as(JSON::Any)["data_sources"].as_a
            sources.map { |s| s["name"].as_s }.should eq ["esql_test_source"]
            datasets = subject.esql.get_dataset.as(JSON::Any)["datasets"].as_a
            datasets.map { |d| d["name"].as_s }.should contain "esql_test_dataset"

            subject.esql.delete_dataset({:name => "esql_test_dataset"}).as(JSON::Any)["acknowledged"].as_bool.should be_true
            subject.esql.delete_data_source({:name => "esql_test_source"}).as(JSON::Any)["acknowledged"].as_bool.should be_true
          ensure
            # Neither is removed by the suite's wipe.
            subject.esql.delete_dataset({:name => "esql_test_dataset", :ignore => 404})
            subject.esql.delete_data_source({:name => "esql_test_source", :ignore => 404})
          end
        end
      end
    end
  end
end
