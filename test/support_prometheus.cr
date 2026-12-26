# A time series data stream with one `cpu_usage` sample (0.5, host "a") for the Prometheus specs.
module Elasticsearch
  module Test
    PROMETHEUS_STREAM = "metrics-crystal.prom-default"

    # Yields the client's data stream and the time to query it at, then removes it
    # (wipe_cluster leaves data streams behind).
    def self.with_prometheus_metric(client, &)
      template = "crystal-prometheus-template"
      cleanup = -> {
        client.perform_request("DELETE", "_data_stream/#{PROMETHEUS_STREAM}", {"ignore" => "404"})
        client.perform_request("DELETE", "_index_template/#{template}", {"ignore" => "404"})
      }
      cleanup.call
      begin
        client.perform_request("PUT", "_index_template/#{template}", {} of String => String, {
          "index_patterns" => [PROMETHEUS_STREAM],
          "data_stream"    => {} of String => String,
          "priority"       => 500,
          "template"       => {
            "settings" => {"index.mode" => "time_series", "number_of_replicas" => 0},
            "mappings" => {"properties" => {
              "host"      => {"type" => "keyword", "time_series_dimension" => true},
              "cpu_usage" => {"type" => "double", "time_series_metric" => "gauge"},
            }},
          },
        })
        now = Time.utc
        client.perform_request("POST", "#{PROMETHEUS_STREAM}/_doc", {"refresh" => "true"},
          {"@timestamp" => now.to_rfc3339, "host" => "a", "cpu_usage" => 0.5})
        yield PROMETHEUS_STREAM, (now + 1.second).to_rfc3339
      ensure
        cleanup.call
      end
    end
  end
end
