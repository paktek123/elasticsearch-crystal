module Elasticsearch
  module API
    module License
      module Actions
        # Get the cluster license.
        #
        # @example
        #
        #     client.license.get
        #
        # @option arguments [String] :local See the Elasticsearch documentation
        # @option arguments [String] :accept_enterprise See the Elasticsearch documentation
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/licensing-apis.html
        #
        def get(arguments = {} of Symbol => String)
          valid_params = [:local, :accept_enterprise]

          method = "GET"
          path = "_license"
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
