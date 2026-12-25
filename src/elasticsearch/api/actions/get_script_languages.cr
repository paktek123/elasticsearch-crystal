module Elasticsearch
  module API
    module Actions
      # Get the supported script types, languages and contexts.
      #
      # @example
      #
      #     client.get_script_languages
      #
      # @see https://www.elastic.co/docs/api/doc/elasticsearch/operation/operation-get-script-languages
      #
      def get_script_languages(arguments = {} of Symbol => String)
        params = Utils.__validate_and_extract_params arguments.dup, [] of Symbol

        perform_request("GET", "_script_language", params).body
      end
    end
  end
end
