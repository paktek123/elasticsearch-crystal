require "../../spec_helper_base"

module Elasticsearch
  module Test
    class SecuritySettingsTest
      include Spec

      # Needs a security-enabled cluster, see Elasticsearch::Test.secured_client.
      context "Security: settings and stats: " do
        if client = Elasticsearch::Test.secured_client
          it "gets the security index settings" do
            settings = client.security.get_settings.as(JSON::Any).as_h
            ["security", "security-profile", "security-tokens"].each { |key| settings.has_key?(key).should be_true }
          end

          it "gets security stats" do
            version = client.info.as(JSON::Any)["version"]["number"].as_s.split('.').first(2).map(&.to_i)
            pending!("requires Elasticsearch >= 9.2") if {version[0], version[1]} < {9, 2}

            client.security.get_stats.as(JSON::Any)["nodes"].as_h.should_not be_empty
          end
        else
          pending "get the security index settings and stats (#{Elasticsearch::Test.secured_skip_reason})" do
          end
        end
      end
    end
  end
end
