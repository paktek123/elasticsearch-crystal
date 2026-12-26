module Elasticsearch
  module API
    module Rollup
      module Actions
        # Search rolled-up data with a limited subset of the Query DSL
        #
        # Deprecated since Elasticsearch 8.11: rollups are replaced by downsampling
        # (see `indices.downsample`).
        #
        # @option arguments [String, Array] :index Indices to search; at most one may be a rollup index (*Required*)
        # @option arguments [Hash] :body The search definition; `size` must be 0 if set (*Required*)
        # @option arguments [Boolean] :rest_total_hits_as_int Whether to return hits.total as an integer
        # @option arguments [Boolean] :typed_keys Whether to prefix aggregation names with their type
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/rollup-search.html
        #
        def rollup_search(arguments = {} of Symbol => String)
          if !arguments.has_key?(:index)
            raise ArgumentError.new("Required argument 'index' missing")
          end
          if !arguments.has_key?(:body)
            raise ArgumentError.new("Required argument 'body' missing")
          end
          valid_params = [
            :rest_total_hits_as_int,
            :typed_keys,
          ]
          method = "POST"
          path = Utils.__pathify Utils.__name_list(arguments[:index], "index"), "_rollup_search"
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = arguments[:body]

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
