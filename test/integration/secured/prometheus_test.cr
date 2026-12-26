require "../../spec_helper_base"
require "../../support_prometheus"

# Form-encoded POST is only accepted over authenticated TLS, on ES 9.5+.
describe "Secured cluster: Prometheus form-encoded POST" do
  if client = Elasticsearch::Test.secured_client
    it "reads the query and a repeated match[] from the body" do
      version = client.info.as(JSON::Any)["version"]["number"].as_s.split('.').map(&.to_i)
      pending!("requires Elasticsearch >= 9.5") if {version[0], version[1]} < {9, 5}

      Elasticsearch::Test.with_prometheus_metric(client) do |stream, time|
        result = client.prometheus.query({:index => stream, :body => {"query" => "cpu_usage", "time" => time}}).as(JSON::Any)
        result["data"]["result"][0]["value"][1].as_s.to_f.should eq 0.5

        selectors = [%(cpu_usage{host="none"}), %(cpu_usage{host="a"})]
        series = client.prometheus.series({:index => stream, :body => {"match[]" => selectors}}).as(JSON::Any)
        series["data"].as_a.map(&.["host"].as_s).should eq ["a"]
      end
    end
  else
    pending "reads the query and a repeated match[] from the body (#{Elasticsearch::Test.secured_skip_reason})" { }
  end
end
