require "../../spec_helper"

# Needs Elasticsearch >= 9.4; skipped on older servers, where the endpoints do not exist.
describe "Prometheus APIs (integration)" do
  client = Elasticsearch::Test.client
  stream = "metrics-crystal.prom-default"
  template = "crystal-prometheus-template"

  # wipe_cluster leaves data streams behind, so they are removed here
  cleanup = -> {
    client.perform_request("DELETE", "_data_stream/#{stream}", {"ignore" => "404"})
    client.perform_request("DELETE", "_index_template/#{template}", {"ignore" => "404"})
  }

  it "queries a TSDS metric" do
    skip_unless_es(">= 9.4")
    cleanup.call
    begin
      client.perform_request("PUT", "_index_template/#{template}", {} of String => String, {
        "index_patterns" => [stream],
        "data_stream"    => {} of String => String,
        "priority"       => 500,
        "template"       => {
          "settings" => {"index.mode" => "time_series"},
          "mappings" => {"properties" => {
            "host"      => {"type" => "keyword", "time_series_dimension" => true},
            "cpu_usage" => {"type" => "double", "time_series_metric" => "gauge"},
          }},
        },
      })
      now = Time.utc
      client.perform_request("POST", "#{stream}/_doc", {"refresh" => "true"},
        {"@timestamp" => now.to_rfc3339, "host" => "a", "cpu_usage" => 0.5})
      time = (now + 1.second).to_rfc3339

      result = client.prometheus.query({:query => "cpu_usage", :time => time, :index => stream}).as(JSON::Any)
      result["status"].as_s.should eq "success"
      result["data"]["result"][0]["value"][1].as_s.to_f.should eq 0.5

      # the second selector matches nothing, so both must have been received
      series = client.prometheus.series({:"match[]" => ["absent_metric", "cpu_usage"], :index => stream}).as(JSON::Any)
      series["data"].as_a.map(&.["host"].as_s).should eq ["a"]

      values = client.prometheus.label_values({:name => "host", :index => stream}).as(JSON::Any)
      values["data"].as_a.map(&.as_s).should eq ["a"]
    ensure
      cleanup.call
    end
  end
end
