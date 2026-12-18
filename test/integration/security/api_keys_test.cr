require "../../spec_helper"

module Elasticsearch
  module Test
    class SecurityApiKeysTest
      include Spec

      # Needs a security-enabled cluster (HTTPS + basic auth, see #15).
      # Skipped unless ES_SECURITY_TEST=1 is set.
      context "Security: API keys: " do
        subject = Elasticsearch::Test::Client.new({:host => "localhost", :port => 9250})

        if ENV["ES_SECURITY_TEST"]? != "1"
          pending "create, get, query, update, authenticate and invalidate an API key (security unavailable)" do
          end
        else
          it "manages an API key" do
            created = subject.security.create_api_key({:refresh => "true", :body => {"name" => "crystal-test-key"}}).as(JSON::Any)
            id = created["id"].as_s

            created["name"].as_s.should eq "crystal-test-key"

            begin
              subject.security.authenticate
              subject.security.get_api_key({:id => id}).as(JSON::Any)["api_keys"].as_a.map(&.["id"].as_s).should contain(id)
              subject.security.query_api_keys({:body => {"query" => {"ids" => {"values" => [id]}}}}).as(JSON::Any)["total"].as_i.should be >= 1
              subject.security.update_api_key({:id => id, :body => {"metadata" => {"k" => "v"}}}).as(JSON::Any)["updated"].as_bool.should be_true
            ensure
              invalidated = subject.security.invalidate_api_key({:body => {"ids" => [id]}}).as(JSON::Any)
              invalidated["invalidated_api_keys"].as_a.map(&.as_s).should contain(id)
            end
          end
        end
      end
    end
  end
end
