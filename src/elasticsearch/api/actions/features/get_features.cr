module Elasticsearch
  module API
    module Features
      module Actions
        # Get a list of features which can be included in snapshots using the feature_states field when creating a snapshot
        #
        # @option arguments [Time] :master_timeout Period to wait for a connection to the master node
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/get-features-api.html
        #
        def get_features(arguments = {} of Symbol => String)
          valid_params = [:master_timeout]
          method = "GET"
          path = "_features"
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
