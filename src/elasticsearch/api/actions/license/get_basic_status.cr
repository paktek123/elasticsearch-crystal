module Elasticsearch
  module API
    module License
      module Actions
        # Check whether the cluster can start a basic license.
        #
        # @example
        #
        #     client.license.get_basic_status
        #
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/licensing-apis.html
        #
        def get_basic_status(arguments = {} of Symbol => String)
          valid_params = [] of Symbol

          method = "GET"
          path = "_license/basic_status"
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
