require "../../spec_helper_base"

module Elasticsearch
  module Test
    class SecurityRolesTest
      include Spec

      # Needs a security-enabled cluster, see Elasticsearch::Test.secured_client.
      context "Security: roles and privileges: " do
        if client = Elasticsearch::Test.secured_client
          it "manages a role and role mapping and checks privileges" do
            name = "crystal-test-role"
            rules = {"field" => {"username" => "crystal-nobody"}}

            begin
              client.security.put_role({:name => name, :refresh => "wait_for", :body => {"cluster" => ["monitor"]}})
              client.security.put_role_mapping({:name => name, :refresh => "wait_for", :body => {"roles" => [name], "enabled" => true, "rules" => rules}})

              client.security.get_role({:name => name}).as(JSON::Any)[name]["cluster"][0].as_s.should eq "monitor"
              client.security.get_role_mapping({:name => name}).as(JSON::Any)[name]["roles"][0].as_s.should eq name

              check = {"cluster" => ["monitor"]}
              client.security.has_privileges({:body => check}).as(JSON::Any)["has_all_requested"].as_bool.should be_true
              client.security.has_privileges({:user => "elastic", :body => check}).as(JSON::Any)["username"].as_s.should eq "elastic"
              client.security.get_user_privileges.as(JSON::Any)["cluster"].as_a.should_not be_empty
              client.security.get_builtin_privileges.as(JSON::Any)["cluster"].as_a.map(&.as_s).should contain("monitor")
            ensure
              client.security.delete_role_mapping({:name => name, :refresh => "wait_for", :ignore => 404})
              client.security.delete_role({:name => name, :refresh => "wait_for", :ignore => 404})
            end
          end
        else
          pending "manage roles and role mappings, check privileges (#{Elasticsearch::Test.secured_skip_reason})" do
          end
        end
      end
    end
  end
end
