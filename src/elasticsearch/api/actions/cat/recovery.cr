module Elasticsearch
  module API
    module Cat
      module Actions
        # Display information about the recovery process (allocating shards)
        #
        # @example Display information for all indices
        #
        #     puts client.cat.recovery
        #
        # @example Display information for a specific index
        #
        #     puts client.cat.recovery index: 'index-a'
        #
        # @example Display information for indices matching a pattern
        #
        #     puts client.cat.recovery index: 'index-*'
        #
        # @example Display header names in the output
        #
        #     puts client.cat.recovery v: true
        #
        # @example Display only specific columns in the output (see the `help` parameter)
        #
        #     puts client.cat.recovery h: ['node', 'index', 'shard', 'percent']
        #
        # @example Display only specific columns in the output, using the short names
        #
        #     puts client.cat.recovery h: 'n,i,s,per'
        #
        # @example Return the information as Ruby objects
        #
        #     client.cat.recovery format: 'json'
        #
        # @option arguments [List] :index A comma-separated list of index names to limit the returned information
        # @option arguments [String] :bytes The unit in which to display byte values (options: b, k, m, g)
        # @option arguments [List] :h Comma-separated list of column names to display -- see the `help` argument
        # @option arguments [Boolean] :v Display column headers as part of the output
        # @option arguments [List] :s Comma-separated list of column names or column aliases to sort by
        # @option arguments [String] :format The output format. Options: 'text', 'json'; default: 'text'
        # @option arguments [Boolean] :help Return information about headers
        # @option arguments [Boolean] :active_only Only include shard recoveries that have not yet completed (default: false)
        # @option arguments [Boolean] :detailed Include detailed information about shard recoveries (default: false)
        # @option arguments [String] :time The unit used to display time values (e.g. ms, s, m, h)
        #
        # @see http://www.elasticsearch.org/guide/en/elasticsearch/reference/master/cat-recovery.html
        #
        def recovery(arguments = {} of Symbol => String)
          arguments = arguments.dup

          valid_params = [
            :bytes,
            :h,
            :help,
            :v,
            :s,
            :active_only,
            :detailed,
            :time,
          ]

          index = Utils.__list_names(arguments.delete(:index), "index")

          method = "GET"

          path = Utils.__pathify "_cat/recovery", Utils.__listify(index)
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
