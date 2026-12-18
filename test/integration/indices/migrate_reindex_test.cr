require "../../spec_helper"
require "json"

module Elasticsearch
  module Test
    class IndicesMigrateReindexTest
      include Spec

      # Needs a live Elasticsearch >= 8.18 on localhost:9250. On older servers the
      # examples return early (the endpoints do not exist there).
      context "Indices: migrate reindex APIs (integration): " do
        subject = Elasticsearch::Test::Client.new({:host => "localhost", :port => 9250})

        # A version that cannot be read raises here, so a broken setup fails loudly
        # instead of silently skipping the examples.
        supported = Elasticsearch::Test.es_version?(">= 8.18")

        cleanup = -> {
          subject.perform_request("DELETE", "_data_stream/test-migrate-ds")
          subject.perform_request("DELETE", "_index_template/test-migrate-template")
          subject.indices.delete({:index => "test-create-from-src,test-create-from-dest"})
        }

        it "create_from copies an index" do
          next unless supported
          cleanup.call
          begin
            subject.indices.create({:index => "test-create-from-src"})
            res = subject.indices.create_from({:source => "test-create-from-src", :dest => "test-create-from-dest"}).as(JSON::Any)
            res["acknowledged"].as_bool.should be_true
          ensure
            cleanup.call
          end
        end

        it "migrate_reindex starts, reports status and cancels for a data stream" do
          next unless supported
          cleanup.call
          begin
            subject.perform_request("PUT", "_index_template/test-migrate-template", {} of String => String, {"index_patterns" => ["test-migrate-ds"], "data_stream" => {} of String => String, "priority" => 500})
            subject.perform_request("PUT", "_data_stream/test-migrate-ds")
            subject.index({:index => "test-migrate-ds", :type => "_doc", :body => {"@timestamp" => "2026-01-01T00:00:00Z", "message" => "hi"}, :op_type => "create", :refresh => true})

            started = subject.indices.migrate_reindex({:body => {"source" => {"index" => "test-migrate-ds"}, "mode" => "upgrade"}}).as(JSON::Any)
            started["acknowledged"].as_bool.should be_true

            status = subject.indices.get_migrate_reindex_status({:index => "test-migrate-ds"}).as(JSON::Any)
            status["complete"].as_bool?.should_not be_nil

            cancelled = subject.indices.cancel_migrate_reindex({:index => "test-migrate-ds"}).as(JSON::Any)
            cancelled["acknowledged"].as_bool.should be_true
          ensure
            cleanup.call
          end
        end
      end
    end
  end
end
