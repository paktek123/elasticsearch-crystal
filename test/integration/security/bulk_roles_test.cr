require "../../spec_helper_base"

module Elasticsearch
  module Test
    class SecurityBulkRolesTest
      include Spec

      # Needs a security-enabled cluster (8.15+), see Elasticsearch::Test.secured_client.
      context "Security: bulk roles and queries: " do
        if client = Elasticsearch::Test.secured_client
          it "puts, queries and deletes roles in bulk" do
            names = ["crystal-bulk-role-a", "crystal-bulk-role-b"]
            roles = names.to_h { |name| {name, {"cluster" => ["monitor"]}} }
            query = {"query" => {"terms" => {"name" => names}}}

            begin
              client.security.bulk_put_role({:refresh => "wait_for", :body => {"roles" => roles}})

              found = client.security.query_role({:body => query}).as(JSON::Any)
              found["roles"].as_a.map(&.["name"].as_s).sort!.should eq names

              deleted = client.security.bulk_delete_role({:refresh => "wait_for", :body => {"names" => names}}).as(JSON::Any)
              deleted["deleted"].as_a.map(&.as_s).sort!.should eq names
              client.security.query_role({:body => query}).as(JSON::Any)["total"].as_i.should eq 0

              client.security.query_user.as(JSON::Any)["users"].as_a.should_not be_nil
            ensure
              client.security.bulk_delete_role({:refresh => "wait_for", :body => {"names" => names}})
            end
          end
        else
          pending "put, query and delete roles in bulk, query users (#{Elasticsearch::Test.secured_skip_reason})" do
          end
        end
      end
    end
  end
end
