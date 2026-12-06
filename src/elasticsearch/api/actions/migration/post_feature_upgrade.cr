module Elasticsearch
  module API
    module Migration
      module Actions
        # Begin upgrades for system features
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/migration-api-feature-upgrade.html
        #
        def post_feature_upgrade(arguments = {} of Symbol => String)
          valid_params = [] of Symbol
          method = "POST"
          path = "_migration/system_features"
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
