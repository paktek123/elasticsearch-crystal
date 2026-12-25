module Elasticsearch
  module API
    module Nodes
      module Actions
        # Clears the archived repositories metering information of the given nodes (Elasticsearch 7.16+).
        #
        # This API is experimental and may change or be removed in a future Elasticsearch release.
        #
        # @example
        #
        #     client.nodes.clear_repositories_metering_archive({:node_id => "_all", :max_archive_version => 5})
        #
        # @option arguments [String, Array] :node_id Node IDs or names to limit the request to (*Required*)
        # @option arguments [Integer] :max_archive_version The highest archive version to clear (*Required*)
        #
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/operation/operation-nodes-clear-repositories-metering-archive
        #
        def clear_repositories_metering_archive(arguments = {} of Symbol => String)
          arguments = arguments.dup
          node_id = Utils.__required_path_list(arguments.delete(:node_id), "node_id")
          version = Utils.__required_path_list(arguments.delete(:max_archive_version), "max_archive_version")

          method = "DELETE"
          path = Utils.__pathify "_nodes", node_id, "_repositories_metering", version
          params = Utils.__validate_and_extract_params arguments, [] of Symbol
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
