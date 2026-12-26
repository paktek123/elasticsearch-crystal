require "../../spec_helper_base"

module Elasticsearch
  module Test
    class SecurityApiKeyGrantTest
      include Spec

      # Needs a security-enabled cluster, see Elasticsearch::Test.secured_client.
      context "Security: grant and bulk update API keys: " do
        if client = Elasticsearch::Test.secured_client
          it "updates the metadata of several API keys at once" do
            ids = [] of String
            begin
              2.times do |i|
                created = client.security.create_api_key({:refresh => "true", :body => {"name" => "crystal-bulk-key-#{i}"}}).as(JSON::Any)
                ids << created["id"].as_s
              end

              result = client.security.bulk_update_api_keys({:body => {"ids" => ids, "metadata" => {"team" => "search"}}}).as(JSON::Any)
              result["updated"].as_a.map(&.as_s).sort!.should eq(ids.sort)

              ids.each do |id|
                key = client.security.get_api_key({:id => id}).as(JSON::Any)["api_keys"][0]
                key["metadata"]["team"].should eq("search")
              end
            ensure
              client.security.invalidate_api_key({:body => {"ids" => ids}}) unless ids.empty?
            end
          end

          it "grants an API key with a password grant" do
            body = {
              "grant_type" => "password",
              "username"   => "elastic",
              "password"   => ENV["ELASTIC_PASSWORD"],
              "api_key"    => {"name" => "crystal-granted-key"},
            }
            granted = client.security.grant_api_key({:refresh => "true", :body => body}).as(JSON::Any)
            id = granted["id"].as_s
            begin
              granted["name"].as_s.should eq("crystal-granted-key")
              client.security.get_api_key({:id => id}).as(JSON::Any)["api_keys"][0]["username"].as_s.should eq("elastic")
            ensure
              client.security.invalidate_api_key({:body => {"ids" => [id]}})
            end
          end
        else
          pending "grant and bulk update API keys (#{Elasticsearch::Test.secured_skip_reason})" do
          end
        end
      end
    end
  end
end
