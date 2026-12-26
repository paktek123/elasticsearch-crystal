module Elasticsearch
  module API
    module Prometheus
      module Actions
        # Find the series matching the selectors (ES 9.4+, technical preview)
        #
        # @option arguments [String,Array] :"match[]" Series selectors, each sent as its own `match[]` parameter (required)
        # @option arguments [String] :start Start time (RFC 3339 or Unix seconds)
        # @option arguments [String] :end End time (RFC 3339 or Unix seconds)
        # @option arguments [Integer] :limit Maximum number of results (0: no limit)
        # @option arguments [String,Array] :index Restricts the indices searched (default: `metrics-*`)
        # @option arguments [Hash,String] :body Sends a form-encoded POST with these parameters
        #   instead of a GET (ES 9.5+, authenticated TLS connections only). Do not repeat a
        #   parameter as an argument and in the body.
        #
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/operation/operation-prometheus-series
        #
        def series(arguments = {} of Symbol => String)
          Prometheus.require_params(arguments, :"match[]")
          path = Prometheus.path(arguments, "series")
          params = Utils.__validate_and_extract_params arguments, [:"match[]", :start, :end, :limit]
          method, body, headers = Prometheus.request_options(arguments)

          perform_request(method, path, params, body, headers).body
        end
      end
    end
  end
end
