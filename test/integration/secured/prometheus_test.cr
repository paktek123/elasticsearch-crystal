require "../../spec_helper_base"

# Form-encoded POST is only accepted over authenticated TLS, on ES 9.5+.
describe "Secured cluster: Prometheus form-encoded POST" do
  if client = Elasticsearch::Test.secured_client
    it "accepts a repeated match[] in the body" do
      version = client.info.as(JSON::Any)["version"]["number"].as_s.split('.').map(&.to_i)
      pending!("requires Elasticsearch >= 9.5") if {version[0], version[1]} < {9, 5}

      result = client.prometheus.labels({:body => {"match[]" => ["up", "down"]}}).as(JSON::Any)
      result["status"].as_s.should eq "success"
    end
  else
    pending "accepts a repeated match[] in the body (#{Elasticsearch::Test.secured_skip_reason})" { }
  end
end
