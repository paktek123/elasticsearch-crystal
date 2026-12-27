module Elasticsearch
  module API
    module Cat
      module Actions
        # Returns information about inference trained models
        #
        # @option arguments [String, Array] :model_id Trained model IDs or wildcard expressions
        # @option arguments [String] :format a short version of the Accept header, e.g. json, yaml
        # @option arguments [List] :h Comma-separated list of column names to display
        # @option arguments [Boolean] :help Return help information
        # @option arguments [Boolean] :v Verbose mode. Display column headers
        # @option arguments [List] :s Comma-separated list of column names or column aliases to sort by
        # @option arguments [String] :bytes The unit used to display byte values (e.g. b, kb, mb, gb)
        # @option arguments [String] :time The unit used to display time values (e.g. ms, s, m, h)
        # @option arguments [Boolean] :allow_no_match Whether to ignore a wildcard that matches nothing
        # @option arguments [Integer] :from Number of results to skip
        # @option arguments [Integer] :size Maximum number of results to return
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/cat-ml-trained-models.html
        #
        def ml_trained_models(arguments = {} of Symbol => String)
          arguments = arguments.dup
          valid_params = [
            :format,
            :h,
            :help,
            :v,
            :s,
            :bytes,
            :time,
            :allow_no_match,
            :from,
            :size,
          ]
          model_id = arguments.delete(:model_id) || ""

          method = "GET"
          path = Utils.__pathify "_cat/ml/trained_models", Utils.__listify(model_id)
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
