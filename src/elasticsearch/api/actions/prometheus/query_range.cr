module Elasticsearch
  module API
    module Prometheus
      module Actions
        # Run a PromQL range query (ES 9.4+, technical preview)
        #
        # @option arguments [String] :query PromQL expression (required)
        # @option arguments [String] :start Start time (required)
        # @option arguments [String] :end End time (required)
        # @option arguments [String] :step Resolution, such as `30s` (required)
        # @option arguments [Integer] :limit Maximum number of results (0: no limit)
        # @option arguments [String] :timeout Evaluation timeout, such as `30s`
        # @option arguments [String,Array] :index Restricts the indices searched (default: `metrics-*`)
        # @option arguments [Hash,String] :body Sends a form-encoded POST with these parameters
        #   instead of a GET (ES 9.5+, authenticated TLS connections only). Do not repeat a
        #   parameter as an argument and in the body.
        #
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/operation/operation-prometheus-query-range
        #
        def query_range(arguments = {} of Symbol => String)
          Prometheus.require_params(arguments, :query, :start, :end, :step)
          path = Prometheus.path(arguments, "query_range")
          params = Utils.__validate_and_extract_params arguments, [:query, :start, :end, :step, :limit, :timeout]
          method, body, headers = Prometheus.request_options(arguments)

          perform_request(method, path, params, body, headers).body
        end
      end
    end
  end
end
