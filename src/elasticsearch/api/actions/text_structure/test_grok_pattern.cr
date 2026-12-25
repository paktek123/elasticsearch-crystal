module Elasticsearch
  module API
    module TextStructure
      module Actions
        # Test a Grok pattern against lines of text (Elasticsearch 8.13+).
        #
        # @example
        #
        #     client.text_structure.test_grok_pattern({:body => {
        #       "grok_pattern" => "Hello %{WORD:name}", "text" => ["Hello world"],
        #     }})
        #
        # @option arguments [Hash] :body The `grok_pattern` and the `text` lines (*Required*)
        # @option arguments [String] :ecs_compatibility ECS compatible Grok patterns (options: disabled, v1)
        #
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/operation/operation-text-structure-test-grok-pattern
        #
        def test_grok_pattern(arguments = {} of Symbol => String)
          raise ArgumentError.new("Required argument 'body' missing") unless arguments.has_key?(:body)

          arguments = arguments.clone

          valid_params = [
            :ecs_compatibility,
          ]
          body = arguments[:body]
          params = Utils.__validate_and_extract_params arguments, valid_params

          perform_request("POST", "_text_structure/test_grok_pattern", params, body).body
        end
      end
    end
  end
end
