module Elasticsearch
  module API
    module License
      module Actions
        # Start a trial license (:type selects the license type).
        #
        # @example
        #
        #     client.license.post_start_trial({:acknowledge => "true"})
        #
        # @option arguments [String] :type See the Elasticsearch documentation
        # @option arguments [String] :acknowledge See the Elasticsearch documentation
        # @option arguments [String] :master_timeout See the Elasticsearch documentation
        #
        # NOTE: query parameters are currently not sent on POST/PUT requests (see
        # issue #12), so the options above have no effect until that is fixed.
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/licensing-apis.html
        #
        def post_start_trial(arguments = {} of Symbol => String)
          valid_params = [:type, :acknowledge, :master_timeout]

          method = "POST"
          path = "_license/start_trial"
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
