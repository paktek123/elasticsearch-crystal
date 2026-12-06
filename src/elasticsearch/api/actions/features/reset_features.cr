module Elasticsearch
  module API
    module Features
      module Actions
        # Reset the internal state of features. EXPERIMENTAL: intended for test use only, it deletes
        # system indices and data. Never call it against a production cluster.
        #
        # @option arguments [Time] :master_timeout Period to wait for a connection to the master node
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/security-api-reset-features.html
        #
        def reset_features(arguments = {} of Symbol => String)
          valid_params = [:master_timeout]
          method = "POST"
          path = "_features/_reset"
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
