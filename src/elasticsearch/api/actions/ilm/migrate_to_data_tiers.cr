module Elasticsearch
  module API
    module ILM
      module Actions
        # Migrate from node attribute allocation to data tiers
        #
        # @option arguments [Boolean] :dry_run Simulate the migration without applying it
        # @option arguments [String] :master_timeout Explicit operation timeout for connection to master node
        # @option arguments [Hash] :body Optional request body (e.g. legacy_template_to_delete)
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/ilm-migrate-to-data-tiers.html
        #
        def migrate_to_data_tiers(arguments = {} of Symbol => String)
          arguments = arguments.dup
          valid_params = [
            :dry_run,
            :master_timeout,
          ]

          body = arguments.delete(:body)

          method = "POST"
          path = Utils.__pathify("_ilm", "migrate_to_data_tiers")
          params = Utils.__validate_and_extract_params arguments, valid_params

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
