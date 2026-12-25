module Elasticsearch
  module API
    module Nodes
      module Actions
        # Returns repositories metering information for the given nodes (Elasticsearch 7.16+).
        #
        # This API is experimental and may change or be removed in a future Elasticsearch release.
        #
        # @example
        #
        #     client.nodes.get_repositories_metering_info({:node_id => "_all"})
        #
        # @option arguments [String, Array] :node_id Node IDs or names to limit the information to (*Required*)
        #
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/operation/operation-nodes-get-repositories-metering-info
        #
        def get_repositories_metering_info(arguments = {} of Symbol => String)
          arguments = arguments.dup
          node_id = Utils.__required_path_list(arguments.delete(:node_id), "node_id")

          method = "GET"
          path = Utils.__pathify "_nodes", node_id, "_repositories_metering"
          params = Utils.__validate_and_extract_params arguments, [] of Symbol
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
