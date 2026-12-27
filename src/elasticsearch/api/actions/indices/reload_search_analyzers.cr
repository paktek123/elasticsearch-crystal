module Elasticsearch
  module API
    module Indices
      module Actions
        # Reload the search analyzers of an index, e.g. after a synonym file changed
        #
        # @option arguments [String | Array(String)] :index Comma-separated String or Array of index names (*Required*)
        # @option arguments [String] :resource Changed resource to reload analyzers from
        # @option arguments [Boolean] :allow_no_indices Whether to ignore if a wildcard expression resolves to no indices
        # @option arguments [String | Array(String)] :expand_wildcards Which indices wildcard expressions expand to
        # @option arguments [Boolean] :ignore_unavailable Whether to ignore unavailable concrete indices
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/indices-reload-analyzers.html
        #
        def reload_search_analyzers(arguments = {} of Symbol => String)
          arguments = arguments.dup
          if !arguments.has_key?(:index)
            raise ArgumentError.new("Required argument 'index' missing")
          end

          valid_params = [
            :resource,
            :allow_no_indices,
            :expand_wildcards,
            :ignore_unavailable,
          ]

          # Array values such as :expand_wildcards are sent as comma-separated lists
          arguments = arguments.transform_values { |v| v.is_a?(Array) ? v.join(",") : v }
          index = arguments.delete(:index)

          method = "POST"
          path = Utils.__pathify(Utils.__name_list(index, "index"), "_reload_search_analyzers")
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
