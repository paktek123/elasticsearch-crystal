module Elasticsearch
  module API
    module Cat
      module Actions
        # Return the most important statistics about indices, across the cluster nodes
        #
        # Use the `help` parameter to display available statistics.
        #
        # @example Display information for all indices
        #
        #     puts client.cat.indices
        #
        # @example Display information for a specific index
        #
        #     puts client.cat.indices index: 'index-a'
        #
        # @example Display information for indices matching a pattern
        #
        #     puts client.cat.indices index: 'index-*'
        #
        # @example Display header names in the output
        #
        #     puts client.cat.indices v: true
        #
        # @example Display only specific columns in the output (see the `help` parameter)
        #
        #     puts client.cat.indices h: ['index', 'docs.count', 'fielddata.memory_size', 'filter_cache.memory_size']
        #
        # @example Display only specific columns in the output, using the short names
        #
        #     puts client.cat.indices h: 'i,dc,ss,mt', v: true
        #
        # @example Return the information as Ruby objects
        #
        #     client.cat.indices format: 'json'
        #
        # @option arguments [List] :index A comma-separated list of index names to limit the returned information
        # @option arguments [String] :bytes The unit in which to display byte values (options: b, k, m, g)
        # @option arguments [Boolean] :pri Limit the returned information on primary shards only (default: false)
        # @option arguments [List] :h Comma-separated list of column names to display -- see the `help` argument
        # @option arguments [Boolean] :v Display column headers as part of the output
        # @option arguments [List] :s Comma-separated list of column names or column aliases to sort by
        # @option arguments [String] :health A health status ("green", "yellow", or "red" to filter only indices
        #                                    matching the specified health status (options: green, yellow, red)
        # @option arguments [String] :format The output format. Options: 'text', 'json'; default: 'text'
        # @option arguments [Boolean] :help Return information about headers
        # @option arguments [Time] :master_timeout Explicit operation timeout for connection to master node
        # @option arguments [String] :expand_wildcards The type of index that wildcard patterns can match, e.g. open,hidden
        # @option arguments [Boolean] :include_unloaded_segments If true, include information from segments that are not loaded into memory (default: false)
        # @option arguments [String] :time The unit used to display time values (e.g. ms, s, m, h)
        #
        # @see http://www.elasticsearch.org/guide/en/elasticsearch/reference/master/cat-indices.html
        #
        def indices(arguments = {} of Symbol => String)
          arguments = arguments.dup
          valid_params = [
            :bytes,
            :h,
            :health,
            :help,
            :master_timeout,
            :pri,
            :v,
            :s,
            :expand_wildcards,
            :include_unloaded_segments,
            :time,
          ]

          index = Utils.__list_names(arguments.delete(:index), "index")

          method = "GET"

          path = Utils.__pathify "_cat/indices", Utils.__listify(index)

          arguments = Utils.__sort_booleans(arguments)
          params = Utils.__validate_and_extract_params arguments, valid_params
          params[:h] = Utils.__list_names(params[:h], "h") if params.has_key? :h

          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
