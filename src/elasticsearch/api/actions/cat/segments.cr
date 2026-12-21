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
        #
        # @see http://www.elasticsearch.org/guide/en/elasticsearch/reference/master/cat-segments.html
        #
        def segments(arguments = {} of Symbol => String)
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
          index = arguments.delete(:index) || ""

          method = "GET"
          path = Utils.__pathify "_cat/segments", Utils.__listify(index.as(String))
          arguments = Utils.__sort_booleans(arguments)
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
