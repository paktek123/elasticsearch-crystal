module Elasticsearch
  module API
    module Actions
      # Return the health of the cluster, by feature (indicator). Elasticsearch 8.7+.
      #
      # @example Full report
      #
      #     client.health_report
      #
      # @example A single feature
      #
      #     client.health_report({:feature => "disk", :verbose => false})
      #
      # @option arguments [String] :feature A feature (indicator) to report on, e.g. master_is_stable, disk, shards_availability
      # @option arguments [Time] :timeout Explicit operation timeout
      # @option arguments [Boolean] :verbose Whether to include verbose details (default: true)
      # @option arguments [Number] :size Limit the number of affected resources returned per indicator
      #
      # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/health-api.html
      #
      def health_report(arguments = {} of Symbol => String)
        valid_params = [
          :timeout,
          :verbose,
          :size,
        ]

        feature = arguments.delete(:feature) || ""

        # perform_request serializes boolean params as bare keys, so `false`
        # would be sent as `verbose=` (truthy); send explicit strings instead.
        verbose = arguments[:verbose]?
        arguments[:verbose] = verbose.to_s if verbose == true || verbose == false

        method = "GET"
        path = Utils.__pathify("_health_report", Utils.__listify(feature.as(String)))
        params = Utils.__validate_and_extract_params arguments, valid_params

        perform_request(method, path, params, nil).body
      end
    end
  end
end
