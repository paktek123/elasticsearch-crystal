module Elasticsearch
  module API
    module Indices
      module Actions
        # Return field usage information for each shard of an index (7.15+, experimental)
        #
        # @option arguments [String | Array(String)] :index Comma-separated String or Array of index names (*Required*)
        # @option arguments [String | Array(String)] :fields Fields to include in the statistics
        # @option arguments [Boolean] :allow_no_indices Whether to ignore if a wildcard expression resolves to no indices
        # @option arguments [String | Array(String)] :expand_wildcards Which indices wildcard expressions expand to
        # @option arguments [Boolean] :ignore_unavailable Whether to ignore unavailable concrete indices
        #
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/operation/operation-indices-field-usage-stats
        #
        def field_usage_stats(arguments = {} of Symbol => String)
          arguments = arguments.dup
          if !arguments.has_key?(:index)
            raise ArgumentError.new("Required argument 'index' missing")
          end

          valid_params = [
            :fields,
            :allow_no_indices,
            :expand_wildcards,
            :ignore_unavailable,
          ]

          # Array values such as :expand_wildcards are sent as comma-separated lists
          arguments = arguments.transform_values { |v| v.is_a?(Array) ? v.join(",") : v }
          index = arguments.delete(:index)

          method = "GET"
          path = Utils.__pathify(Utils.__name_list(index, "index"), "_field_usage_stats")
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
