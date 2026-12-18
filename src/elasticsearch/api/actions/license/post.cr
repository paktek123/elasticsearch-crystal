module Elasticsearch
  module API
    module License
      module Actions
        # Update the cluster license.
        #
        # @example
        #
        #     client.license.post(body: {licenses: [license_hash]})
        #
        # @option arguments [Hash] :body The license definition (*Required*)
        # @option arguments [String] :acknowledge See the Elasticsearch documentation
        # @option arguments [String] :master_timeout See the Elasticsearch documentation
        # @option arguments [String] :timeout See the Elasticsearch documentation
        #
        # NOTE: query parameters are currently not sent on POST/PUT requests (see
        # issue #12), so the options above have no effect until that is fixed.
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/licensing-apis.html
        #
        def post(arguments = {} of Symbol => String)
          if !arguments.has_key?(:body)
            raise ArgumentError.new("Required argument 'body' missing")
          end

          valid_params = [:acknowledge, :master_timeout, :timeout]

          method = "PUT"
          path = "_license"
          # Read the body first: extracting params removes :body from arguments.
          body = arguments[:body]
          params = Utils.__validate_and_extract_params arguments, valid_params, [:body]

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
