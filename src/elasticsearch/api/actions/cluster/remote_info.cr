module Elasticsearch
  module API
    module Cluster
      module Actions
        # Returns the configured remote cluster information (cross-cluster search/replication).
        #
        # @example
        #
        #     client.cluster.remote_info
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/cluster-remote-info.html
        #
        def remote_info(arguments = {} of Symbol => String)
          valid_params = [] of Symbol

          method = "GET"
          path = "_remote/info"
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
