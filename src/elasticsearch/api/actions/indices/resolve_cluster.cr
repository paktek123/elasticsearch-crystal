module Elasticsearch
  module API
    module Indices
      module Actions
        # Show which clusters (local and remote) a cross-cluster index expression would hit (8.13+)
        #
        # @option arguments [String | Array(String)] :name Index expressions, such as `logs*,remote1:logs*`, as a comma-separated String
        #                                            or an Array. Omit to list all remote clusters (8.18+); the options
        #                                            other than :timeout then are rejected by Elasticsearch.
        # @option arguments [Boolean] :ignore_unavailable Whether missing or closed concrete targets are ignored
        # @option arguments [Boolean] :allow_no_indices Whether to allow expressions that resolve to no indices
        # @option arguments [String] :expand_wildcards Which indices wildcards match (options: open, closed, hidden, none, all)
        # @option arguments [Boolean] :ignore_throttled Whether to ignore frozen indices (deprecated since 7.16; requires :name)
        # @option arguments [Time] :timeout Maximum time to wait for remote clusters to respond
        #
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/operation/operation-indices-resolve-cluster
        #
        def resolve_cluster(arguments = {} of Symbol => String)
          valid_params = [
            :ignore_unavailable,
            :allow_no_indices,
            :expand_wildcards,
            :ignore_throttled,
            :timeout,
          ]

          arguments = arguments.dup
          # Only an absent :name means "all remote clusters"; a blank one is an error.
          name = arguments.has_key?(:name) ? Utils.__name_list(arguments.delete(:name), "name") : ""

          method = "GET"
          path = Utils.__pathify("_resolve", "cluster", name)
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
