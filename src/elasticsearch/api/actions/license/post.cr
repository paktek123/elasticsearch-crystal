module Elasticsearch
  module API
    module License
      module Actions
        # Update the cluster license (requires a :body with the license).
        #
        # @example
        #
        #     client.license.post
        #
        # @option arguments [String] :acknowledge See the Elasticsearch documentation
        # @option arguments [String] :master_timeout See the Elasticsearch documentation
        # @option arguments [String] :timeout See the Elasticsearch documentation
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/licensing-apis.html
        #
        def post(arguments = {} of Symbol => String)
          valid_params = [:acknowledge, :master_timeout, :timeout]

          method = "PUT"
          path = "_license"
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = arguments[:body] || ""

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
