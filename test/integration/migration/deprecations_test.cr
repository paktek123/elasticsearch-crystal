require "../../spec_helper"

module Elasticsearch
  module Test
    class MigrationDeprecationsTest
      include Spec

      context "Migration: Deprecations: " do
        subject = Elasticsearch::Test::Client.new({:host => "localhost", :port => 9250})

        it "returns deprecation info for the cluster" do
          subject.migration.deprecations.should match /cluster_settings/
        end

        it "returns deprecation info for an index" do
          subject.indices.create({:index => "test_deprecations"})
          subject.migration.deprecations({:index => "test_deprecations"}).should match /index_settings/
          subject.indices.delete({:index => "test_deprecations"})
        end
      end
    end
  end
end
