module Elasticsearch
  module API
    module Prometheus
      module Actions
        # Get metric metadata (ES 9.5+, technical preview)
        #
        # @option arguments [String] :metric Restrict to one metric
        # @option arguments [Integer] :limit Maximum number of results (0: no limit)
        # @option arguments [Integer] :limit_per_metric Maximum entries per metric
        # @option arguments [String,Array] :index Restricts the indices searched (default: `metrics-*`)
        #
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/operation/operation-prometheus-metadata
        #
        def metadata(arguments = {} of Symbol => String)
          path = Prometheus.path(arguments, "metadata")
          params = Utils.__validate_and_extract_params arguments, [:metric, :limit, :limit_per_metric]

          perform_request("GET", path, params, nil).body
        end
      end
    end
  end
end
