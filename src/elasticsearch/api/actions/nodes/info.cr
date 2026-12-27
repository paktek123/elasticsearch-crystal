module Elasticsearch
  module API
    module Nodes
      module Actions
        # Returns information about nodes in the cluster (cluster settings, JVM version, etc).
        #
        # Use the `metric` option to limit the information to specific types (eg. `http`), and
        # the `node_id` option to limit it to specific node(s).
        #
        # @example Return information about JVM
        #
        #     client.nodes.info metric: 'jvm'
        #
        # @example Pass a list of metrics
        #
        #     client.nodes.info metric: ['http', 'network']
        #
        # @option arguments [List] :node_id A comma-separated list of node IDs or names to limit the returned information;
        #                                   use `_local` to return information from the node you're connecting to, leave
        #                                   empty to get information from all nodes
        # @option arguments [List] :metric Limit the information returned to the specified metrics
        # @option arguments [Boolean] :flat_settings Return settings in flat format (default: false)
        # @option arguments [Time] :timeout Explicit operation timeout
        #
        # @see http://elasticsearch.org/guide/reference/api/admin-cluster-nodes-info/
        #
        def info(arguments = {} of Symbol => String)
          arguments = arguments.dup
          valid_params = [:flat_settings, :timeout]

          method = "GET"

          if arguments.has_key? :node_id
            node_id = arguments[:node_id]
          else
            node_id = ""
          end

          if arguments.has_key? :metric
            # `metric` is a path part: take it out of the arguments so it is not also sent as a query param
            metric = arguments.delete(:metric)
          else
            metric = ""
          end

          path = Utils.__pathify "_nodes", Utils.__listify(node_id), Utils.__listify(metric)

          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
