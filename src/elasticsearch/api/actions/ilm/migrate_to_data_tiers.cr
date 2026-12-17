module Elasticsearch
  module API
    module ILM
      module Actions
        # Migrate from node attribute allocation to data tiers
        #
        # @note The :dry_run and :master_timeout query parameters are intentionally not
        #   accepted yet: the transport does not send query parameters on POST requests, so
        #   a "dry run" would really migrate. They will be added once it does.
        #
        # @option arguments [Hash] :body Optional request body (e.g. legacy_template_to_delete)
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/ilm-migrate-to-data-tiers.html
        #
        def migrate_to_data_tiers(arguments = {} of Symbol => String)
          valid_params = [] of Symbol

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
