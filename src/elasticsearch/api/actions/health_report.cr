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
      # @option arguments [List] :feature A feature (indicator) to report on, e.g. master_is_stable, disk, shards_availability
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

        args = arguments.dup
        feature = args.delete(:feature) || ""

        method = "GET"
        path = Utils.__pathify("_health_report", Utils.__encode_name_list(Utils.__list_argument(feature)))
        validated = Utils.__validate_and_extract_params args, valid_params

        # Send explicit strings in a separate hash: perform_request serializes boolean
        # params as bare keys, so `false` would go out as `verbose=` (truthy), and
        # writing a String back into the caller's hash does not compile for Bool/Int hashes.
        params = {} of Symbol => String
        validated.each { |key, value| params[key] = value.to_s }

        perform_request(method, path, params, nil).body
      end
    end
  end
end
