require "../../spec_helper_base"

module Elasticsearch
  module Test
    class SecurityPrivilegesTest
      include Spec

      # Needs a security-enabled cluster, see Elasticsearch::Test.secured_client.
      context "Security: application privileges and caches: " do
        if client = Elasticsearch::Test.secured_client
          it "puts, gets, clears caches for and deletes an application privilege" do
            app = "crystaltest-app"
            privilege = {:application => app, :name => "read"}

            begin
              body = {app => {"read" => {"actions" => ["data:read/*"]}}}
              client.security.put_privileges({:body => body, :refresh => "wait_for"}).as(JSON::Any)[app]["read"]["created"].as_bool.should be_true

              client.security.get_privileges(privilege).as(JSON::Any)[app]["read"]["actions"][0].as_s.should eq "data:read/*"
              client.security.get_privileges({:application => app}).as(JSON::Any)[app].as_h.keys.should eq ["read"]
              client.security.get_privileges.as(JSON::Any).as_h.has_key?(app).should be_true

              [
                client.security.clear_cached_privileges({:application => app}),
                client.security.clear_cached_realms({:realms => "*", :usernames => ["crystal-nobody"]}),
                client.security.clear_cached_roles({:name => ["crystal-nobody", "crystal-nobody-2"]}),
                client.security.clear_api_key_cache({:ids => "*"}),
              ].each do |response|
                response.as(JSON::Any)["_nodes"]["failed"].as_i.should eq 0
              end

              client.security.delete_privileges(privilege.merge({:refresh => "wait_for"})).as(JSON::Any)[app]["read"]["found"].as_bool.should be_true
            ensure
              client.security.delete_privileges(privilege.merge({:refresh => "wait_for", :ignore => 404}))
            end
          end
        else
          pending "manage application privileges and clear security caches (#{Elasticsearch::Test.secured_skip_reason})" do
          end
        end
      end
    end
  end
end
