module Elasticsearch
  module API
    module Cat
      module Actions
        # Returns information about existing templates
        #
        # @option arguments [String] :name A pattern that returned template names must match
        # @option arguments [String] :format a short version of the Accept header, e.g. json, yaml
        # @option arguments [Boolean] :local Return local information, do not retrieve the state from master node (default: false)
        # @option arguments [Time] :master_timeout Explicit operation timeout for connection to master node
        # @option arguments [List] :h Comma-separated list of column names to display
        # @option arguments [Boolean] :help Return help information
        # @option arguments [Boolean] :v Verbose mode. Display column headers
        # @option arguments [List] :s Comma-separated list of column names or column aliases to sort by
        # @option arguments [String] :bytes The unit used to display byte values (e.g. b, kb, mb, gb)
        # @option arguments [String] :time The unit used to display time values (e.g. ms, s, m, h)
        #
        # @see http://www.elastic.co/guide/en/elasticsearch/reference/master/cat-templates.html
        #
        def templates(arguments = {} of Symbol => String)
          arguments = arguments.dup
          valid_params = [
            :format,
            :local,
            :master_timeout,
            :h,
            :help,
            :v,
            :s,
            :bytes,
            :time,
          ]
          name = arguments.delete(:name) || ""

          method = "GET"
          # The name filter is part of the path: GET _cat/templates/{name}
          path = Utils.__pathify "_cat/templates", Utils.__listify(name)
          arguments = Utils.__sort_booleans(arguments)
          params = Utils.__validate_and_extract_params arguments, valid_params
          params[:h] = Utils.__listify(Utils.__list_names(params[:h], "h")) if params.has_key?(:h)
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
