require "../../spec_helper"

module Elasticsearch
  module Test
    class IngestGeoIpStatsTest
      include Spec

      context "Ingest: GeoIP Stats: " do
        subject = Elasticsearch::Test.client

        it "returns download statistics" do
          response = subject.ingest.geo_ip_stats.as(JSON::Any)
          response["stats"].as_h.has_key?("successful_downloads").should be_true
        end
      end
    end
  end
end
