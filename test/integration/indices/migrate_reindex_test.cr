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

        supported = begin
          info = JSON.parse(subject.info.to_s)
          parts = info["version"]["number"].as_s.split('.').map { |x| x.to_i? || 0 }
          parts[0] > 8 || (parts[0] == 8 && parts[1] >= 18)
        rescue
          false
        end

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
            res = JSON.parse(subject.indices.create_from({:source => "test-create-from-src", :dest => "test-create-from-dest"}).to_s)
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
            subject.index({:index => "test-migrate-ds", :body => {"@timestamp" => "2026-01-01T00:00:00Z", "message" => "hi"}, :op_type => "create", :refresh => true})

            started = JSON.parse(subject.indices.migrate_reindex({:body => {"source" => {"index" => "test-migrate-ds"}, "mode" => "upgrade"}}).to_s)
            started["acknowledged"].as_bool.should be_true

            status = JSON.parse(subject.indices.get_migrate_reindex_status({:index => "test-migrate-ds"}).to_s)
            status["complete"].as_bool?.should_not be_nil

            cancelled = JSON.parse(subject.indices.cancel_migrate_reindex({:index => "test-migrate-ds"}).to_s)
            cancelled["acknowledged"].as_bool.should be_true
          ensure
            cleanup.call
          end
        end
      end
    end
  end
end
