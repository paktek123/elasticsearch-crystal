require "../../spec_helper_base"

# Integration test against a secured cluster (ES 8.x/9.x default install), run with
# `make run-secure-test`.
#
# Requires spec_helper_base (not spec_helper): the plain helper waits for, and wipes, an
# unsecured cluster at ES_CRYSTAL_TEST_URL. The client here comes from
# Elasticsearch::Test.secured_client, see there for the environment variables.
describe "Secured cluster" do
  if client = Elasticsearch::Test.secured_client
    it "connects over https with basic auth" do
      client.perform_request("GET", "").status.should eq 200
      client.info.as(JSON::Any)["tagline"].as_s.should eq "You Know, for Search"
    end

    it "is rejected with wrong credentials" do
      bad = Elasticsearch::Test.secured_client(password: "wrong").not_nil!
      expect_raises(Elasticsearch::AuthenticationError) do
        bad.perform_request("GET", "")
      end
    end
  else
    pending "connects over https with basic auth (#{Elasticsearch::Test.secured_skip_reason})" { }
  end
end
