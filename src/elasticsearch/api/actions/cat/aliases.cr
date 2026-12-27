module Elasticsearch
  module API
    module Cat
      module Actions
        # Returns information about aliases, including associated routing values and filters.
        #
        # @example Display all aliases in the cluster
        #
        #     puts client.cat.aliases
        #
        # @example Display indices for the 'year-2013' alias
        #
        #     puts client.cat.aliases name: 'year-2013'
        #
        # @example Display header names in the output
        #
        #     puts client.cat.aliases v: true
        #
        # @example Return only the 'alias' and 'index' columns
        #
        #     puts client.cat.aliases h: ['alias', 'index']
        #
        # @example Return only the 'alias' and 'index' columns, using short names
        #
        #     puts client.cat.aliases h: 'a,i'
        #
        # @example Return the output sorted by the alias name
        #
        #     puts client.cat.aliases s: 'alias'
        #
        # @example Return the information as Ruby objects
        #
        #     client.cat.aliases format: 'json'
        #
        # @option arguments [List] :name A comma-separated list of alias names to return
        # @option arguments [List] :h Comma-separated list of column names to display -- see the `help` argument
        # @option arguments [Boolean] :v Display column headers as part of the output
        # @option arguments [List] :s Comma-separated list of column names or column aliases to sort by
        # @option arguments [String] :format The output format. Options: 'text', 'json'; default: 'text'
        # @option arguments [Boolean] :help Return information about headers
        # @option arguments [Boolean] :local Return local information, do not retrieve the state from master node
        #                                    (default: false). 8.x only, removed in 9.0.
        # @option arguments [Time] :master_timeout Explicit operation timeout for connection to master node
        # @option arguments [String] :expand_wildcards The type of index that wildcard patterns can match, e.g. open,hidden
        # @option arguments [String] :bytes The unit used to display byte values (e.g. b, kb, mb, gb)
        # @option arguments [String] :time The unit used to display time values (e.g. ms, s, m, h)
        #
        # @see http://www.elasticsearch.org/guide/en/elasticsearch/reference/master/cat-aliases.html
        #
        def aliases(arguments = {} of Symbol => String)
          arguments = arguments.dup
          valid_params = [
            # `local` is 8.x only (removed in 9.0); kept so 8.19 users keep working.
            :local,
            :master_timeout,
            :h,
            :help,
            :v,
            :s,
            :bytes,
            :expand_wildcards,
            :time,
          ]

          name = arguments.delete(:name) || ""

          method = "GET"
          path = Utils.__pathify "_cat/aliases", Utils.__listify(Utils.__list_names(name, "name"))
          arguments = Utils.__sort_booleans(arguments)

          params = Utils.__validate_and_extract_params arguments, valid_params
          params[:h] = Utils.__listify(Utils.__list_names(params[:h], "h")) if params.has_key? :h

          body = nil
          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
