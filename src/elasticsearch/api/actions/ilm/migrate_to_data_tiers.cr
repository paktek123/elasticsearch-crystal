module Elasticsearch
  module API
    module ILM
      module Actions
        # Migrate from node attribute allocation to data tiers (use :dry_run to preview)
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/index-lifecycle-management-api.html
        #
        def migrate_to_data_tiers(arguments = {} of Symbol => String)
          valid_params = [:dry_run, :master_timeout]

          method = "POST"
          path = Utils.__pathify("_ilm", "migrate_to_data_tiers")
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = arguments[:body]?

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
