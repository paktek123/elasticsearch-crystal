module Elasticsearch
  module API
    module Indices
      module Actions
        # Resolve the names and types of indices, aliases and data streams matching a name or wildcard expression
        #
        # @option arguments [String | Array(String)] :name Names or wildcard expressions to resolve, as a comma-separated String or an Array (*Required*)
        # @option arguments [String] :expand_wildcards Whether to expand wildcard expressions to concrete indices
        #                                              (options: open, closed, hidden, none, all)
        # @option arguments [Boolean] :ignore_unavailable Whether specified concrete indices should be ignored when unavailable
        # @option arguments [Boolean] :allow_no_indices Whether to ignore if a wildcard expression resolves to no indices
        # @option arguments [String] :mode Comma-separated index modes to filter by (9.2+)
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/indices-resolve-index-api.html
        #
        def resolve_index(arguments = {} of Symbol => String)
          arguments = arguments.dup

          if !arguments.has_key?(:name)
            raise ArgumentError.new("Required argument 'name' missing")
          end

          valid_params = [
            :expand_wildcards,
            :ignore_unavailable,
            :allow_no_indices,
            :mode,
          ]

          name = arguments.delete(:name)

          method = "GET"
          path = Utils.__pathify("_resolve", "index", Utils.__name_list(name, "name"))
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
