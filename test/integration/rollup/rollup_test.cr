require "../../spec_helper"

module Elasticsearch
  module Test
    class RollupTest
      include Spec

      context "Rollup: " do
        subject = Elasticsearch::Test.client

        it "returns no jobs and no capabilities on a cluster without rollups" do
          subject.rollup.get_jobs.as(JSON::Any)["jobs"].as_a.empty?.should be_true
          subject.rollup.get_rollup_caps.as(JSON::Any).as_h.empty?.should be_true
          subject.rollup.get_rollup_index_caps({:index => "crystal-rollup-*"}).as(JSON::Any).as_h.empty?.should be_true
        end

        # ES 8.15+ refuses new rollup jobs on clusters without existing rollup usage.
        it "cannot create a job on a cluster without rollup usage" do
          job = {
            "index_pattern" => "crystal-raw-*",
            "rollup_index"  => "crystal-rolled",
            "cron"          => "*/30 * * * * ?",
            "page_size"     => 100,
            "groups"        => {"date_histogram" => {"field" => "timestamp", "fixed_interval" => "1h"}},
          }
          expect_raises(Elasticsearch::BadRequestError, "don't have any rollup usage") do
            subject.rollup.put_job({:id => "crystal-test", :body => job})
          end
        end
      end
    end
  end
end
