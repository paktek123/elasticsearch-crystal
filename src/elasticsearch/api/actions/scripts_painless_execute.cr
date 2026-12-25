module Elasticsearch
  module API
    module Actions
      # Run a Painless script and return the result (experimental).
      #
      # @example
      #
      #     client.scripts_painless_execute({:body => {"script" => {"source" => "1 + 1"}}})
      #
      # @option arguments [Hash] :body The `script`, and optionally `context` and `context_setup` (*Required*)
      #
      # @see https://www.elastic.co/docs/api/doc/elasticsearch/operation/operation-scripts-painless-execute
      #
      def scripts_painless_execute(arguments = {} of Symbol => String)
        raise ArgumentError.new("Required argument 'body' missing") unless arguments[:body]?

        params = Utils.__validate_and_extract_params arguments.dup, [] of Symbol

        perform_request("POST", "_scripts/painless/_execute", params, arguments[:body]?).body
      end
    end
  end
end
