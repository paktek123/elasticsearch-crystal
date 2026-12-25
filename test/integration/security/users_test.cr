require "../../spec_helper_base"

module Elasticsearch
  module Test
    class SecurityUsersTest
      include Spec

      # Needs a security-enabled cluster, see Elasticsearch::Test.secured_client.
      context "Security: native users: " do
        if client = Elasticsearch::Test.secured_client
          it "manages a user" do
            # The space exercises percent-encoding of the username
            name = "crystal test #{Random::Secure.hex(4)}"
            user = {:username => name, :refresh => "true"}
            fetch = -> { client.security.get_user({:username => name}).as(JSON::Any)[name] }

            created = client.security.put_user({:username => name, :refresh => "true", :body => {"password" => Random::Secure.hex(16), "roles" => [] of String}}).as(JSON::Any)
            begin
              created["created"].as_bool.should be_true
              fetch.call["enabled"].as_bool.should be_true

              client.security.disable_user({:username => name})
              fetch.call["enabled"].as_bool.should be_false
              client.security.enable_user({:username => name})
              fetch.call["enabled"].as_bool.should be_true

              client.security.change_password({:username => name, :refresh => "true", :body => {"password" => Random::Secure.hex(16)}})
            ensure
              client.security.delete_user(user.dup).as(JSON::Any)["found"].as_bool.should be_true
            end
          end
        else
          pending "create, get, disable, enable, change password and delete a user (#{Elasticsearch::Test.secured_skip_reason})" do
          end
        end
      end
    end
  end
end
