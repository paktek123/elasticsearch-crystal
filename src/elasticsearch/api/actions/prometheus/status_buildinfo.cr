module Elasticsearch
  module API
    module Prometheus
      module Actions
        # Get build information in the Prometheus format (ES 9.5+, technical preview)
        #
        # @option arguments [String,Array] :index Restricts the indices searched (default: `metrics-*`)
        #
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/operation/operation-prometheus-status-buildinfo
        #
        def status_buildinfo(arguments = {} of Symbol => String)
          path = Prometheus.path(arguments, "status/buildinfo")
          params = Utils.__validate_and_extract_params arguments, [] of Symbol

          perform_request("GET", path, params, nil).body
        end
      end
    end
  end
end
