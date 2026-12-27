module Elasticsearch
  module API
    module Nodes
      module Actions
        # Returns REST actions usage information for the selected nodes.
        #
        # @example
        #
        #     client.nodes.usage({:metric => "rest_actions"})
        #
        # @option arguments [List] :node_id Comma-separated list of node IDs or names to limit the returned
        #                                   information; use `_local` for the connected node, leave empty for all nodes
        # @option arguments [List] :metric Limit the information returned to the specified metrics
        #                                  (`_all`, `rest_actions`, `aggregations`)
        # @option arguments [Time] :timeout Explicit operation timeout
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/cluster-nodes-usage.html
        #
        def usage(arguments = {} of Symbol => String)
          arguments = arguments.dup
          valid_params = [:timeout]

          node_id = arguments.delete(:node_id) || ""
          metric = arguments.delete(:metric) || ""
          if node_id.to_s.matches?(%r{[/?#\\]|\.\.})
            raise ArgumentError.new("Invalid 'node_id'")
          end
          valid_metrics = ["_all", "rest_actions", "aggregations"]
          metric.to_s.split(',').reject(&.strip.empty?).each do |m|
            unless valid_metrics.includes?(m.strip)
              raise ArgumentError.new("Invalid metric '#{m.strip}', expected one of: #{valid_metrics.join(", ")}")
            end
          end

          method = "GET"
          path = Utils.__pathify "_nodes", Utils.__listify(node_id.to_s), "usage", Utils.__listify(metric.to_s)
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
