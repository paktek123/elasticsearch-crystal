module Elasticsearch
  module API
    module Actions
      # Get the contexts in which scripts can run, with their methods.
      #
      # @example
      #
      #     client.get_script_context
      #
      # @see https://www.elastic.co/docs/api/doc/elasticsearch/operation/operation-get-script-context
      #
      def get_script_context(arguments = {} of Symbol => String)
        params = Utils.__validate_and_extract_params arguments.dup, [] of Symbol

        perform_request("GET", "_script_context", params).body
      end
    end
  end
end
