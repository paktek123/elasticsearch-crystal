module Elasticsearch
  module API
    module CCR
      module Actions
        # Get cluster-wide cross-cluster replication statistics
        #
        # @option arguments [Time] :master_timeout Explicit operation timeout for connection to master node
        # @option arguments [Time] :timeout Explicit operation timeout
        #
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/operation/operation-ccr-stats
        #
        def stats(arguments = {} of Symbol => String)
          valid_params = [:master_timeout, :timeout]

          arguments = arguments.dup

          method = "GET"
          path = Utils.__pathify("_ccr", "stats")
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
