module Elasticsearch
  module API
    module License
      module Actions
        # Delete the cluster license.
        #
        # @example
        #
        #     client.license.delete
        #
        # @option arguments [String] :master_timeout See the Elasticsearch documentation
        # @option arguments [String] :timeout See the Elasticsearch documentation
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/licensing-apis.html
        #
        def delete(arguments = {} of Symbol => String)
          valid_params = [:master_timeout, :timeout]

          method = "DELETE"
          path = "_license"
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
