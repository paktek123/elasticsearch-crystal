module Elasticsearch
  module API
    module Eql
      module Actions
        # Run an EQL (Event Query Language) search
        #
        # @option arguments [String] :index Comma-separated list of index names to scope the operation (*Required*)
        # @option arguments [Hash] :body The EQL search definition: `query` (*Required*), `filter`, `size`,
        #                                `fetch_size`, `fields`, `tiebreaker_field`, `timestamp_field`,
        #                                `event_category_field`, `result_position`, `runtime_mappings`, ... (*Required*)
        # @option arguments [Boolean] :allow_no_indices Whether to ignore if a wildcard indices expression resolves into no concrete indices
        # @option arguments [Boolean] :allow_partial_search_results Whether partial search results are returned on shard failures or timeouts
        # @option arguments [Boolean] :allow_partial_sequence_results Whether partial sequence results are returned on shard failures or timeouts
        # @option arguments [Boolean] :ccs_minimize_roundtrips Whether network round-trips between the local and remote clusters are minimized for cross-cluster search
        # @option arguments [String] :expand_wildcards Whether to expand wildcard expression to concrete indices that are open, closed or both
        # @option arguments [Boolean] :ignore_unavailable Whether specified concrete indices should be ignored when unavailable
        # @option arguments [Time] :keep_alive Period for which the search and its results are stored on the cluster
        # @option arguments [Boolean] :keep_on_completion If true, the search and its results are stored on the cluster
        # @option arguments [Time] :wait_for_completion_timeout Timeout duration to wait for the request to finish
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/eql-search-api.html
        #
        def search(arguments = {} of Symbol => String)
          if !arguments.has_key?(:index)
            raise ArgumentError.new("Required argument 'index' missing")
          end
          if !arguments.has_key?(:body)
            raise ArgumentError.new("Required argument 'body' missing")
          end
          valid_params = [
            :allow_no_indices,
            :allow_partial_search_results,
            :allow_partial_sequence_results,
            :ccs_minimize_roundtrips,
            :expand_wildcards,
            :ignore_unavailable,
            :keep_alive,
            :keep_on_completion,
            :wait_for_completion_timeout,
          ]
          # GET (also allowed by the spec) is used because the transport sends query params
          # and a Content-Type header, together with the body, only for GET.
          method = "GET"
          path = Utils.__pathify Utils.__listify(arguments[:index].as(String)), "_eql/search"
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = arguments[:body]

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
