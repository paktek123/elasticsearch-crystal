require "../../spec_helper_base"

module Elasticsearch
  module Test
    class SecurityUserProfilesTest
      include Spec

      # Needs a security-enabled cluster, see Elasticsearch::Test.secured_client.
      context "Security: user profiles: " do
        if client = Elasticsearch::Test.secured_client
          it "activates, gets, updates and disables the profile of a native user" do
            name = "crystal-profile-#{Random::Secure.hex(4)}"
            password = Random::Secure.hex(16)
            client.security.put_user({:username => name, :refresh => "true", :body => {"password" => password, "roles" => ["monitoring_user"]}})
            uid = nil
            begin
              activated = client.security.activate_user_profile({:body => {"grant_type" => "password", "username" => name, "password" => password}}).as(JSON::Any)
              uid = id = activated["uid"].as_s
              fetch = -> { client.security.get_user_profile({:uid => id, :data => "*"}).as(JSON::Any)["profiles"][0] }
              fetch.call["user"]["username"].should eq(name)

              client.security.update_user_profile_data({:uid => id, :refresh => "true", :body => {"labels" => {"team" => "search"}, "data" => {"theme" => "dark"}}})
              profile = fetch.call
              profile["labels"]["team"].should eq("search")
              profile["data"]["theme"].should eq("dark")

              suggest = -> { client.security.suggest_user_profiles({:body => {"name" => name}}).as(JSON::Any)["profiles"].as_a.map(&.["uid"].as_s) }
              suggest.call.should contain(id)
              checked = client.security.has_privileges_user_profile({:body => {"uids" => [id], "privileges" => {"cluster" => ["monitor"]}}}).as(JSON::Any)
              checked["has_privilege_uids"].as_a.map(&.as_s).should eq([id])

              client.security.disable_user_profile({:uid => id, :refresh => "true"})
              fetch.call["enabled"].as_bool.should be_false
              suggest.call.should_not contain(id)
              client.security.enable_user_profile({:uid => id, :refresh => "true"})
              fetch.call["enabled"].as_bool.should be_true
            ensure
              # Profiles cannot be deleted, so leave this one disabled
              client.security.disable_user_profile({:uid => uid}) if uid
              client.security.delete_user({:username => name, :refresh => "true"})
            end
          end
        else
          pending "activate, get, update and disable a user profile (#{Elasticsearch::Test.secured_skip_reason})" do
          end
        end
      end
    end
  end
end
