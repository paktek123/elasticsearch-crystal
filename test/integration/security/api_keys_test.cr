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

            begin
              subject.security.authenticate
              subject.security.get_api_key({:id => id})
              subject.security.query_api_keys({:body => {"query" => {"ids" => {"values" => [id]}}}})
              subject.security.update_api_key({:id => id, :refresh => "true", :body => {"metadata" => {"k" => "v"}}})
            ensure
              subject.security.invalidate_api_key({:body => {"ids" => [id]}})
            end
          end
        end
      end
    end
  end
end
