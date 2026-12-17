module Elasticsearch
  module API
    module Xpack
      module Actions
        # Get usage information for features.
        #
        # @example
        #
        #     client.xpack.usage
        #
        # @option arguments [String] :master_timeout See the Elasticsearch documentation
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/usage-api.html
        #
        def usage(arguments = {} of Symbol => String)
          valid_params = [:master_timeout]

          method = "GET"
          path = "_xpack/usage"
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
