module Elasticsearch
  module API
    module Transform
      module Actions
        # Turn upgrade mode on or off (Elasticsearch 8.18+, not public on serverless).
        #
        # With `:enabled => true` all transform tasks on the cluster are paused until this is
        # called again with `:enabled => false`.
        #
        # @option arguments [Boolean] :enabled Whether upgrade mode is on (default: false)
        # @option arguments [Time] :timeout Period to wait for a response
        #
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/operation/operation-transform-set-upgrade-mode
        def set_upgrade_mode(arguments = {} of Symbol => String)
          valid_params = [:enabled, :timeout]

          method = "POST"
          path = "_transform/set_upgrade_mode"
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
