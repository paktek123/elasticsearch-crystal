module Elasticsearch
  module API
    module Cat
      module Actions
        # Returns information about component templates
        #
        # @option arguments [String, Array] :name A name or pattern of component templates to return
        # @option arguments [String] :format a short version of the Accept header, e.g. json, yaml
        # @option arguments [List] :h Comma-separated list of column names to display
        # @option arguments [Boolean] :help Return help information
        # @option arguments [Boolean] :v Verbose mode. Display column headers
        # @option arguments [List] :s Comma-separated list of column names or column aliases to sort by
        # @option arguments [String] :bytes The unit used to display byte values (e.g. b, kb, mb, gb)
        # @option arguments [String] :time The unit used to display time values (e.g. ms, s, m, h)
        # @option arguments [Boolean] :local Return local information, do not retrieve the state from master node
        # @option arguments [Time] :master_timeout Explicit operation timeout for connection to master node
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/cat-component-templates.html
        #
        def component_templates(arguments = {} of Symbol => String)
          arguments = arguments.dup
          valid_params = [
            :format,
            :h,
            :help,
            :v,
            :s,
            :bytes,
            :time,
            :local,
            :master_timeout,
          ]
          name = arguments.delete(:name) || ""

          method = "GET"
          path = Utils.__pathify "_cat/component_templates", Utils.__listify(name)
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
