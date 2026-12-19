module Elasticsearch
  module API
    module Actions
      # List the running reindex tasks (Elasticsearch 9.5+)
      #
      # @option arguments [Boolean] :detailed Return detailed task information (default: false)
      #
      # @see https://www.elastic.co/guide/en/elasticsearch/reference/master/docs-reindex.html
      #
      def list_reindex(arguments = {} of Symbol => String)
        valid_params = [:detailed]

        arguments = arguments.clone

        method = "GET"
        path = "_reindex"
        params = Utils.__validate_and_extract_params arguments, valid_params
        body = nil

        perform_request(method, path, params, body).body
      end
    end
  end
end
