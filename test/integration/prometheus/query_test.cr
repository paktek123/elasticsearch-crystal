require "../../spec_helper"
require "../../support_prometheus"

# Needs Elasticsearch >= 9.4; skipped on older servers, where the endpoints do not exist.
describe "Prometheus APIs (integration)" do
  client = Elasticsearch::Test.client

  it "queries a TSDS metric" do
    skip_unless_es(">= 9.4")
    Elasticsearch::Test.with_prometheus_metric(client) do |stream, time|
      result = client.prometheus.query({:query => "cpu_usage", :time => time, :index => stream}).as(JSON::Any)
      result["status"].as_s.should eq "success"
      result["data"]["result"][0]["value"][1].as_s.to_f.should eq 0.5

      # the first selector matches no series, so both must have been received
      selectors = [%(cpu_usage{host="none"}), %(cpu_usage{host="a"})]
      series = client.prometheus.series({:"match[]" => selectors, :index => stream}).as(JSON::Any)
      series["data"].as_a.map(&.["host"].as_s).should eq ["a"]

      values = client.prometheus.label_values({:name => "host", :index => stream}).as(JSON::Any)
      values["data"].as_a.map(&.as_s).should eq ["a"]
    end
  end
end
