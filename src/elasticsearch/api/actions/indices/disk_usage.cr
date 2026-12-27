module Elasticsearch
  module API
    module Indices
      module Actions
        # Analyze the disk usage of each field of an index or data stream (7.15+, experimental)
        #
        # @option arguments [String | Array(String)] :index Comma-separated String or Array of index names (*Required*)
        # @option arguments [Boolean] :run_expensive_tasks Must be `true`, otherwise Elasticsearch rejects the request
        # @option arguments [Boolean] :flush Whether to flush before the analysis (default: true)
        # @option arguments [Boolean] :allow_no_indices Whether to ignore if a wildcard expression resolves to no indices
        # @option arguments [String | Array(String)] :expand_wildcards Which indices wildcard expressions expand to
        # @option arguments [Boolean] :ignore_unavailable Whether to ignore unavailable concrete indices
        #
        # @see https://www.elastic.co/docs/reference/elasticsearch/rest-apis/index-disk-usage
        #
        def disk_usage(arguments = {} of Symbol => String)
          arguments = arguments.dup
          if !arguments.has_key?(:index)
            raise ArgumentError.new("Required argument 'index' missing")
          end

          valid_params = [
            :run_expensive_tasks,
            :flush,
            :allow_no_indices,
            :expand_wildcards,
            :ignore_unavailable,
          ]

          # Array values such as :expand_wildcards are sent as comma-separated lists
          arguments = arguments.transform_values { |v| v.is_a?(Array) ? v.join(",") : v }
          index = arguments.delete(:index)

          method = "POST"
          path = Utils.__pathify(Utils.__name_list(index, "index"), "_disk_usage")
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
