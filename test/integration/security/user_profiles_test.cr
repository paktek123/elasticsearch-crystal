require "../../spec_helper_base"

# Yields the profile uid of a new native user that has the `monitor` cluster privilege.
private def with_user_profile(client, &)
  name = "crystal-profile-#{Random::Secure.hex(4)}"
  password = Random::Secure.hex(16)
  uid = nil
  begin
    client.security.put_role({:name => name, :refresh => "true", :body => {"cluster" => ["monitor"]}})
    client.security.put_user({:username => name, :refresh => "true", :body => {"password" => password, "roles" => [name]}})
    activated = client.security.activate_user_profile({:body => {"grant_type" => "password", "username" => name, "password" => password}}).as(JSON::Any)
    uid = activated["uid"].as_s
    yield uid, name
  ensure
    # Profiles cannot be deleted, so leave this one disabled
    client.security.disable_user_profile({:uid => uid}) if uid
    client.security.delete_user({:username => name, :refresh => "true", :ignore => 404})
    client.security.delete_role({:name => name, :refresh => "true", :ignore => 404})
  end
end

module Elasticsearch
  module Test
    class SecurityUserProfilesTest
      include Spec

      # Needs a security-enabled cluster, see Elasticsearch::Test.secured_client.
      context "Security: user profiles: " do
        if client = Elasticsearch::Test.secured_client
          it "activates, gets, updates, disables and enables the profile of a native user" do
            with_user_profile(client) do |uid, name|
              fetch = -> { client.security.get_user_profile({:uid => uid, :data => "*"}).as(JSON::Any)["profiles"][0] }
              fetch.call["user"]["username"].should eq(name)

              client.security.update_user_profile_data({:uid => uid, :refresh => "true", :body => {"labels" => {"team" => "search"}, "data" => {"theme" => "dark"}}})
              profile = fetch.call
              profile["labels"]["team"].should eq("search")
              profile["data"]["theme"].should eq("dark")

              client.security.disable_user_profile({:uid => uid, :refresh => "true"})
              fetch.call["enabled"].as_bool.should be_false
              client.security.enable_user_profile({:uid => uid, :refresh => "true"})
              fetch.call["enabled"].as_bool.should be_true
            end
          end

          # Needs a Standard or higher (or trial) license before Elasticsearch 9.4
          it "suggests profiles and checks their privileges" do
            with_user_profile(client) do |uid, name|
              suggest = -> { client.security.suggest_user_profiles({:body => {"name" => name}}).as(JSON::Any)["profiles"].as_a.map(&.["uid"].as_s) }
              begin
                suggest.call.should contain(uid)
              rescue ex : Elasticsearch::AuthorizationError
                raise ex unless ex.message.to_s.includes?("non-compliant for [user-profile-collaboration]")
                pending!("the cluster license does not include user profile collaboration")
              end

              checked = client.security.has_privileges_user_profile({:body => {"uids" => [uid], "privileges" => {"cluster" => ["monitor"]}}}).as(JSON::Any)
              checked["has_privilege_uids"].as_a.map(&.as_s).should eq([uid])

              client.security.disable_user_profile({:uid => uid, :refresh => "true"})
              suggest.call.should_not contain(uid)
            end
          end
        else
          pending "user profile APIs (#{Elasticsearch::Test.secured_skip_reason})" do
          end
        end
      end
    end
  end
end
