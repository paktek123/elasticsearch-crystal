require "../spec_helper"

module Elasticsearch
  module Test
    # Records the request instead of sending it, so path and argument handling
    # can be verified without a running Elasticsearch.
    class RecordingIndicesClient < Elasticsearch::API::Indices::IndicesClient
      getter last_method = ""
      getter last_path = ""

      def perform_request(method, path, params = {} of String => String, body = {} of String => String | Nil)
        @last_method = method
        @last_path = path
        HTTP::Client::Response.new(200, "{}")
      end
    end

    class IndicesMigrateReindexUnitTest
      include Spec

      context "Indices: migrate reindex APIs (unit): " do
        subject = RecordingIndicesClient.new({:host => "localhost", :port => 9250})

        it "migrate_reindex requires a body" do
          expect_raises(ArgumentError) { subject.migrate_reindex({} of Symbol => String) }
        end

        it "migrate_reindex posts to /_migration/reindex" do
          subject.migrate_reindex({:body => {"reindex" => {"source" => {"index" => "ds"}, "mode" => "upgrade"}}})
          subject.last_method.should eq("POST")
          subject.last_path.should eq("_migration/reindex")
        end

        it "get_migrate_reindex_status requires an index" do
          expect_raises(ArgumentError) { subject.get_migrate_reindex_status({} of Symbol => String) }
        end

        it "get_migrate_reindex_status gets the escaped status path" do
          subject.get_migrate_reindex_status({:index => "ds"})
          subject.last_method.should eq("GET")
          subject.last_path.should eq("_migration/reindex/ds/_status")
        end

        it "cancel_migrate_reindex requires an index" do
          expect_raises(ArgumentError) { subject.cancel_migrate_reindex({} of Symbol => String) }
        end

        it "cancel_migrate_reindex posts to the cancel path" do
          subject.cancel_migrate_reindex({:index => "ds"})
          subject.last_method.should eq("POST")
          subject.last_path.should eq("_migration/reindex/ds/_cancel")
        end

        it "create_from requires source and dest" do
          expect_raises(ArgumentError) { subject.create_from({:source => "a"}) }
          expect_raises(ArgumentError) { subject.create_from({:dest => "b"}) }
        end

        it "create_from uses PUT with a body and POST without" do
          subject.create_from({:source => "a", :dest => "b", :body => {"settings_override" => {} of String => String}})
          subject.last_method.should eq("PUT")
          subject.last_path.should eq("_create_from/a/b")
          subject.create_from({:source => "a", :dest => "b"})
          subject.last_method.should eq("POST")
        end
      end
    end
  end
end
