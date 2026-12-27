module Elasticsearch
  module API
    module Transform
      module Actions
        # Upgrade all transforms to the latest format (Elasticsearch 7.16+, not public on serverless)
        #
        # @option arguments [Boolean] :dry_run Only report what would be upgraded (default: false)
        # @option arguments [Time] :timeout Period to wait for a response
        #
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/operation/operation-transform-upgrade-transforms
        def upgrade_transforms(arguments = {} of Symbol => String)
          valid_params = [:dry_run, :timeout]

          method = "POST"
          path = "_transform/_upgrade"
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
