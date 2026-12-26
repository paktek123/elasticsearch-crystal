require "../../spec_helper_base"
require "random/secure"

# Marks the example pending when the cluster license does not cover the API.
private def licensed(&)
  yield
rescue ex : Elasticsearch::AuthorizationError
  raise ex unless ex.message.try(&.includes?("license is non-compliant"))
  pending!(ex.message.to_s)
end

module Elasticsearch
  module Test
    class SecurityTokensTest
      include Spec

      # Needs a security-enabled cluster, see Elasticsearch::Test.secured_client.
      context "Security: tokens: " do
        if client = Elasticsearch::Test.secured_client
          it "authenticates with an access token and invalidates it" do
            # The basic license of Elasticsearch 8.19 does not include the token service
            grant = {"grant_type" => "password", "username" => "elastic", "password" => ENV["ELASTIC_PASSWORD"]}
            token = licensed { client.security.get_token({:body => grant}).as(JSON::Any) }

            begin
              bearer = Elasticsearch::Test.secured_client(bearer_token: token["access_token"].as_s).not_nil!
              user = bearer.security.authenticate.as(JSON::Any)
              user["username"].as_s.should eq "elastic"
              user["authentication_type"].as_s.should eq "token"
            ensure
              {"token" => "access_token", "refresh_token" => "refresh_token"}.each do |param, field|
                invalidated = client.security.invalidate_token({:body => {param => token[field].as_s}}).as(JSON::Any)
                invalidated["error_count"].as_i.should eq 0
              end
            end
          end

          it "manages a service token" do
            account = {:namespace => "elastic", :service => "fleet-server"}
            named = account.merge({:name => "crystal-test-#{Random::Secure.hex(8)}"})
            client.security.get_service_accounts(account).as(JSON::Any).as_h.keys.should eq ["elastic/fleet-server"]
            created = client.security.create_service_token(named).as(JSON::Any)

            begin
              bearer = Elasticsearch::Test.secured_client(bearer_token: created["token"]["value"].as_s).not_nil!
              bearer.security.authenticate.as(JSON::Any)["username"].as_s.should eq "elastic/fleet-server"
              credentials = client.security.get_service_credentials(account).as(JSON::Any)
              credentials["tokens"].as_h.keys.should contain(named[:name])
              client.security.clear_cached_service_tokens(named)
            ensure
              client.security.delete_service_token(named).as(JSON::Any)["found"].as_bool.should be_true
            end
          end

          it "creates a service token with a generated name" do
            account = {:namespace => "elastic", :service => "fleet-server"}
            name = client.security.create_service_token(account).as(JSON::Any)["token"]["name"].as_s
            client.security.delete_service_token(account.merge({:name => name})).as(JSON::Any)["found"].as_bool.should be_true
          end

          it "manages a user-managed service account" do
            version = client.info.as(JSON::Any)["version"]["number"].as_s.split('.').map(&.to_i)
            pending!("requires Elasticsearch >= 9.6") if {version[0], version[1]} < {9, 6}

            account = {:namespace => "crystal-test", :service => "svc-#{Random::Secure.hex(8)}"}
            body = {"roles" => ["monitoring_user"], "enabled" => false}
            created = client.security.put_user_managed_service_account(account.merge({:body => body})).as(JSON::Any)

            begin
              created["created"].as_bool.should be_true
              found = client.security.get_service_accounts(account.merge({:type => "user_managed", :with_profile_uid => "true"})).as(JSON::Any)
              found["#{account[:namespace]}/#{account[:service]}"]["enabled"].as_bool.should be_false
            ensure
              client.security.delete_user_managed_service_account(account).as(JSON::Any)["found"].as_bool.should be_true
            end
          end

          it "manages a cross-cluster API key" do
            access = {"search" => [{"names" => ["crystal-test-*"]}]}
            body = {"name" => "crystal-test-ccs", "access" => access}
            # Needs an Enterprise or trial license
            created = licensed { client.security.create_cross_cluster_api_key({:body => body}).as(JSON::Any) }
            id = created["id"].as_s

            begin
              updated = client.security.update_cross_cluster_api_key({:id => id, :body => {"access" => access, "metadata" => {"k" => "v"}}})
              updated.as(JSON::Any)["updated"].as_bool.should be_true
            ensure
              invalidated = client.security.invalidate_api_key({:body => {"ids" => [id]}}).as(JSON::Any)
              invalidated["invalidated_api_keys"].as_a.map(&.as_s).should contain(id)
            end
          end
        else
          pending "access tokens, service tokens and cross-cluster API keys (#{Elasticsearch::Test.secured_skip_reason})" do
          end
        end
      end
    end
  end
end
