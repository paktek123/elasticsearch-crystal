module Elasticsearch
  module API
    module License
      module Actions
        # Start a basic license.
        #
        # @example
        #
        #     client.license.post_start_basic
        #
        # @option arguments [String] :acknowledge See the Elasticsearch documentation
        # @option arguments [String] :master_timeout See the Elasticsearch documentation
        # @option arguments [String] :timeout See the Elasticsearch documentation
        #
        # NOTE: query parameters are currently not sent on POST/PUT requests (see
        # issue #12), so the options above have no effect until that is fixed.
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/licensing-apis.html
        #
        def post_start_basic(arguments = {} of Symbol => String)
          valid_params = [:acknowledge, :master_timeout, :timeout]

          method = "POST"
          path = "_license/start_basic"
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
