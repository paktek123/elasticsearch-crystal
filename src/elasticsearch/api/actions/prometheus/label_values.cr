module Elasticsearch
  module API
    module Prometheus
      module Actions
        # Get the values of a label (ES 9.4+, technical preview)
        #
        # @option arguments [String] :name Label name (required)
        # @option arguments [String,Array] :"match[]" Series selectors, each sent as its own `match[]` parameter
        # @option arguments [String] :start Start time (RFC 3339 or Unix seconds)
        # @option arguments [String] :end End time (RFC 3339 or Unix seconds)
        # @option arguments [Integer] :limit Maximum number of results (0: no limit)
        # @option arguments [String,Array] :index Restricts the indices searched (default: `metrics-*`)
        #
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/operation/operation-prometheus-label-values
        #
        def label_values(arguments = {} of Symbol => String)
          Prometheus.require_params(arguments, :name)
          name = Utils.__path_segment(arguments[:name]?, "name")
          path = Prometheus.path(arguments, "label/#{name}/values")
          params = Utils.__validate_and_extract_params arguments, [:"match[]", :start, :end, :limit]

          perform_request("GET", path, params, nil).body
        end
      end
    end
  end
end
