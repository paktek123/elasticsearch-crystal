require "../../spec_helper_base"

# Needs a cluster with TLS, so it runs with `make run-secure-test`.
describe "ssl.certificates" do
  if client = Elasticsearch::Test.secured_client
    it "lists the certificates of the cluster" do
      certificates = client.ssl.certificates.as(JSON::Any).as_a
      certificates.empty?.should be_false
      certificates.first["path"].as_s.empty?.should be_false
    end
  else
    pending "lists the certificates of the cluster (#{Elasticsearch::Test.secured_skip_reason})" { }
  end
end
