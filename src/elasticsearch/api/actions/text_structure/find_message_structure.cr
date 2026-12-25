module Elasticsearch
  module API
    module TextStructure
      module Actions
        # Find the structure of a list of log messages (Elasticsearch 8.15+).
        #
        # @example
        #
        #     client.text_structure.find_message_structure({:body => {"messages" => [
        #       "2024-01-01T10:00:00Z INFO started", "2024-01-01T10:00:01Z INFO ready",
        #     ]}})
        #
        # @option arguments [Hash] :body The `messages` to analyze (*Required*)
        # @option arguments [String,Array] :column_names Column names for `delimited` text
        # @option arguments [String] :delimiter Delimiter character for `delimited` text
        # @option arguments [String] :ecs_compatibility ECS compatible Grok patterns (options: disabled, v1)
        # @option arguments [Boolean] :explain Include an explanation of the result
        # @option arguments [String] :format The format (options: ndjson, xml, delimited, semi_structured_text)
        # @option arguments [String] :grok_pattern Grok pattern for `semi_structured_text`
        # @option arguments [String] :quote Quote character for `delimited` text
        # @option arguments [Boolean] :should_trim_fields Trim whitespace from `delimited` values
        # @option arguments [Boolean] :should_parse_recursively Parse nested `ndjson` objects recursively
        # @option arguments [Time] :timeout Maximum time the analysis may take
        # @option arguments [String] :timestamp_field The field holding the primary timestamp
        # @option arguments [String] :timestamp_format The Java time format of the timestamp
        #
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/operation/operation-text-structure-find-message-structure
        #
        def find_message_structure(arguments = {} of Symbol => String)
          raise ArgumentError.new("Required argument 'body' missing") unless arguments.has_key?(:body)

          arguments = arguments.clone

          valid_params = [
            :column_names,
            :delimiter,
            :ecs_compatibility,
            :explain,
            :format,
            :grok_pattern,
            :quote,
            :should_parse_recursively,
            :should_trim_fields,
            :timeout,
            :timestamp_field,
            :timestamp_format,
          ]

          body = arguments[:body]
          params = Utils.__validate_and_extract_params arguments, valid_params
          if (columns = params[:column_names]?).is_a?(Array)
            params = params.merge({:column_names => Utils.__list_argument(columns)})
          end

          perform_request("POST", "_text_structure/find_message_structure", params, body).body
        end
      end
    end
  end
end
