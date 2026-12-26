module Elasticsearch
  module API
    module DanglingIndices
      module Actions
        # List the dangling indices: index data on a node that is absent from the cluster state
        #
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/operation/operation-dangling-indices-list-dangling-indices
        #
        def list_dangling_indices(arguments = {} of Symbol => String)
          valid_params = [] of Symbol

          method = "GET"
          path = "_dangling"
          params = Utils.__validate_and_extract_params arguments.dup, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
