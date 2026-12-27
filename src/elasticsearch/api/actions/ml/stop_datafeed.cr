module Elasticsearch
  module API
    module ML
      module Actions
        # Stop one or more datafeeds
        #
        # @option arguments [String, Array] :datafeed_id Datafeed IDs, wildcards or `_all` (*Required*)
        # @option arguments [Hash] :body The settings, such as `force` (optional)
        # @option arguments [Boolean] :allow_no_match Do not fail when a wildcard matches nothing
        # @option arguments [Boolean] :close_job Also close the anomaly detection job (Elasticsearch 9.3+)
        # @option arguments [Boolean] :force Stop the datafeed forcefully
        # @option arguments [Time] :timeout Time to wait for the datafeed to stop
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/group/endpoint-ml-datafeed
        #
        def stop_datafeed(arguments = {} of Symbol => String)
          datafeed_id = Utils.__name_list(arguments[:datafeed_id]?, "datafeed_id")
          body = arguments[:body]?
          valid_params = [:allow_no_match, :close_job, :force, :timeout, :datafeed_id]
          method = "POST"
          path = Utils.__pathify "_ml/datafeeds", datafeed_id, "_stop"
          params = Utils.__validate_and_extract_params arguments.dup, valid_params, [:datafeed_id]

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
