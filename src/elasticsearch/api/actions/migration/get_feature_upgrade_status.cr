module Elasticsearch
  module API
    module Migration
      module Actions
        # Find out whether system features need to be upgraded or not
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/migration-api-feature-upgrade.html
        #
        def get_feature_upgrade_status(arguments = {} of Symbol => String)
          valid_params = [] of Symbol
          method = "GET"
          path = "_migration/system_features"
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
