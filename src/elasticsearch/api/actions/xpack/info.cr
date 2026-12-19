module Elasticsearch
  module API
    module Xpack
      module Actions
        # Get information about installed and enabled features.
        #
        # @example
        #
        #     client.xpack.info
        #
        # @option arguments [String] :categories See the Elasticsearch documentation
        # @option arguments [String] :accept_enterprise See the Elasticsearch documentation
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/info-api.html
        #
        def info(arguments = {} of Symbol => String)
          valid_params = [:categories, :accept_enterprise]

          method = "GET"
          path = "_xpack"
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
