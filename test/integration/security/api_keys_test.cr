require "../../spec_helper_base"

module Elasticsearch
  module Test
    class SecurityApiKeysTest
      include Spec

      # Needs a security-enabled cluster, see Elasticsearch::Test.secured_client.
      context "Security: API keys: " do
        if client = Elasticsearch::Test.secured_client
          it "manages an API key" do
            created = client.security.create_api_key({:refresh => "true", :body => {"name" => "crystal-test-key"}}).as(JSON::Any)
            id = created["id"].as_s

            created["name"].as_s.should eq "crystal-test-key"

            begin
              client.security.authenticate
              client.security.get_api_key({:id => id}).as(JSON::Any)["api_keys"].as_a.map(&.["id"].as_s).should contain(id)
              client.security.query_api_keys({:body => {"query" => {"ids" => {"values" => [id]}}}}).as(JSON::Any)["total"].as_i.should be >= 1
              client.security.update_api_key({:id => id, :body => {"metadata" => {"k" => "v"}}}).as(JSON::Any)["updated"].as_bool.should be_true
            ensure
              invalidated = client.security.invalidate_api_key({:body => {"ids" => [id]}}).as(JSON::Any)
              invalidated["invalidated_api_keys"].as_a.map(&.as_s).should contain(id)
            end
          end
        else
          pending "create, get, query, update, authenticate and invalidate an API key (#{Elasticsearch::Test.secured_skip_reason})" do
          end
        end
      end
    end
  end
end
