module Elasticsearch
  module API
    module TextStructure
      module Actions
        # Find the structure of a text sample (NDJSON, XML, delimited or log text).
        #
        # A String `:body` is sent unchanged; an Array is serialised as NDJSON. Either way
        # the `Content-Type` is `application/x-ndjson`.
        #
        # @example
        #
        #     client.text_structure.find_structure({:body => "name,age\nalice,30\nbob,41\n", :format => "delimited"})
        #
        # @option arguments [String,Array] :body The text to analyze (*Required*)
        # @option arguments [String] :charset The character set of the text
        # @option arguments [Boolean] :has_header_row Whether `delimited` text has a header row
        # @option arguments [Number] :line_merge_size_limit Maximum characters in a merged message
        # @option arguments [Number] :lines_to_sample Number of lines to analyze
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
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/find-structure.html
        #
        def find_structure(arguments = {} of Symbol => String)
          raise ArgumentError.new("Required argument 'body' missing") unless arguments.has_key?(:body)

          arguments = arguments.clone

          valid_params = [
            :charset,
            :column_names,
            :delimiter,
            :ecs_compatibility,
            :explain,
            :format,
            :grok_pattern,
            :has_header_row,
            :line_merge_size_limit,
            :lines_to_sample,
            :quote,
            :should_parse_recursively,
            :should_trim_fields,
            :timeout,
            :timestamp_field,
            :timestamp_format,
          ]

          body = arguments[:body]
          payload = case body
                    when String then body
                    when Array  then Utils.__ndjson(body)
                    else             raise ArgumentError.new(":body must be a String or an Array, got #{body.class}")
                    end
          params = Utils.__validate_and_extract_params arguments, valid_params
          if (columns = params[:column_names]?).is_a?(Array)
            params = params.merge({:column_names => Utils.__list_argument(columns)})
          end

          perform_request("POST", "_text_structure/find_structure", params, payload, ndjson: true).body
        end
      end
    end
  end
end
