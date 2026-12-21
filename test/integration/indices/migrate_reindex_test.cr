require "../../spec_helper"
require "json"

module Elasticsearch
  module Test
    class IndicesMigrateReindexTest
      include Spec

      # Needs a live Elasticsearch >= 8.18 (see ES_CRYSTAL_TEST_URL). On older servers the
      # examples are skipped (the endpoints do not exist there).
      context "Indices: migrate reindex APIs (integration): " do
        subject = Elasticsearch::Test.client

        cleanup = -> {
          # missing resources are fine: errors raise now, so ignore 404
          subject.perform_request("DELETE", "_data_stream/test-migrate-ds", {"ignore" => "404"})
          subject.perform_request("DELETE", "_index_template/test-migrate-template", {"ignore" => "404"})
          subject.indices.delete({:index => "test-create-from-src,test-create-from-dest", :ignore => 404})
        }

        it "create_from copies an index" do
          skip_unless_es(">= 8.18")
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
          skip_unless_es(">= 8.18")
          cleanup.call
          begin
            subject.perform_request("PUT", "_index_template/test-migrate-template", {} of String => String, {"index_patterns" => ["test-migrate-ds"], "data_stream" => {} of String => String, "priority" => 500})
            subject.indices.create_data_stream({:name => "test-migrate-ds"})
            # `client.index` needs an :id; POST to _doc on a data stream always creates.
            subject.perform_request("POST", "test-migrate-ds/_doc", {"refresh" => "true"}, {"@timestamp" => "2026-01-01T00:00:00Z", "message" => "hi"})

            started = subject.indices.migrate_reindex({:body => {"source" => {"index" => "test-migrate-ds"}, "mode" => "upgrade"}}).as(JSON::Any)
            started["acknowledged"].as_bool.should be_true

            status = subject.indices.get_migrate_reindex_status({:index => "test-migrate-ds"}).as(JSON::Any)
            status["complete"].as_bool?.should_not be_nil

            # A data stream without old-version backing indices may already be done, in which
            # case there is nothing left to cancel and Elasticsearch answers 404.
            begin
              cancelled = subject.indices.cancel_migrate_reindex({:index => "test-migrate-ds"}).as(JSON::Any)
              cancelled["acknowledged"].as_bool.should be_true
            rescue Elasticsearch::NotFoundError
            end
          ensure
            cleanup.call
          end
        end
      end
    end
  end
end
