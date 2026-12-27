module Elasticsearch
  module API
    module Cat
      module Actions
        # Display information about the segments in the shards of an index
        #
        # @example Display information for all indices
        #
        #     puts client.cat.segments
        #
        # @option arguments [List] :index A comma-separated list of index names to limit the returned information
        # @option arguments [String] :bytes The unit in which to display byte values (options: b, k, m, g)
        # @option arguments [List] :h Comma-separated list of column names to display
        # @option arguments [Boolean] :help Return help information
        # @option arguments [Boolean] :v Verbose mode. Display column headers
        # @option arguments [List] :s Comma-separated list of column names or column aliases to sort by
        # @option arguments [Boolean] :allow_closed Allow closed indices to be returned instead of raising an error (default: false)
        # @option arguments [Boolean] :allow_no_indices Allow index expressions that resolve to no indices (default: true)
        # @option arguments [String] :expand_wildcards The type of index that wildcard patterns can match, e.g. open,hidden
        # @option arguments [Boolean] :ignore_throttled Ignore concrete, expanded or aliased indices when frozen (default: false)
        # @option arguments [Boolean] :ignore_unavailable Ignore missing, closed or otherwise unavailable concrete targets (default: false)
        # @option arguments [Boolean] :local Compute the list of selected nodes from the local cluster state instead of the master node's (default: false)
        # @option arguments [Time] :master_timeout Period to wait for a connection to the master node (default: 30s)
        # @option arguments [String] :time The unit used to display time values (e.g. ms, s, m, h)
        #
        # @see http://www.elasticsearch.org/guide/en/elasticsearch/reference/master/cat-segments.html
        #
        def segments(arguments = {} of Symbol => String)
          arguments = arguments.dup

          valid_params = [
            :bytes,
            :h,
            :help,
            :v,
            :s,
            :allow_closed,
            :allow_no_indices,
            :expand_wildcards,
            :ignore_throttled,
            :ignore_unavailable,
            :local,
            :master_timeout,
            :time,
          ]
          index = Utils.__list_names(arguments.delete(:index), "index")

          method = "GET"
          path = Utils.__pathify "_cat/segments", Utils.__listify(index)
          arguments = Utils.__sort_booleans(arguments)
          params = Utils.__validate_and_extract_params arguments, valid_params
          params[:h] = Utils.__list_names(params[:h], "h") if params.has_key?(:h)
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
