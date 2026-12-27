module Elasticsearch
  module API
    module ML
      module Actions
        # Get configuration information for datafeeds
        #
        # @option arguments [String, Array] :datafeed_id Datafeed IDs, wildcards supported (optional; omit for all)
        # @option arguments [Boolean] :allow_no_match Do not fail when a wildcard matches nothing
        # @option arguments [Boolean] :exclude_generated Omit generated fields
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/group/endpoint-ml-datafeed
        #
        def get_datafeeds(arguments = {} of Symbol => String)
          datafeed_id = arguments.has_key?(:datafeed_id) ? Utils.__name_list(arguments[:datafeed_id]?, "datafeed_id") : ""
          valid_params = [:allow_no_match, :exclude_generated, :datafeed_id]
          method = "GET"
          path = Utils.__pathify "_ml/datafeeds", datafeed_id
          params = Utils.__validate_and_extract_params arguments.dup, valid_params, [:datafeed_id]

          perform_request(method, path, params, nil).body
        end
      end
    end
  end
end
