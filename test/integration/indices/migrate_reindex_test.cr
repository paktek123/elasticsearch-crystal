require "../../spec_helper"

module Elasticsearch
  module Test
    class IndicesMigrateReindexTest
      include Spec

      # Requires a live Elasticsearch >= 8.18 on localhost:9250 (not run in CI without it).
      context "Indices: migrate reindex APIs (integration): " do
        subject = Elasticsearch::Test::Client.new({:host => "localhost", :port => 9250})

        Spec.after_each do
          subject.indices.delete({:index => "test-create-from-src"})
          subject.indices.delete({:index => "test-create-from-dest"})
        end

        it "create_from copies an index" do
          subject.indices.create({:index => "test-create-from-src"})
          subject.indices.create_from({:source => "test-create-from-src", :dest => "test-create-from-dest"})
        end

        it "migrate_reindex starts, reports status and cancels for a data stream" do
          subject.indices.migrate_reindex({:body => {"reindex" => {"source" => {"index" => "test-migrate-ds"}, "mode" => "upgrade"}}})
          subject.indices.get_migrate_reindex_status({:index => "test-migrate-ds"})
          subject.indices.cancel_migrate_reindex({:index => "test-migrate-ds"})
        end
      end
    end
  end
end
