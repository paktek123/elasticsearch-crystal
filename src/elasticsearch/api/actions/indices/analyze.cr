module Elasticsearch
  module API
    module Indices
      module Actions
        # Return the result of the analysis process (tokens)
        #
        # Allows to "test-drive" the Elasticsearch analysis process by performing the analysis on the
        # same text with different analyzers. An ad-hoc analysis chain can be built from specific
        # _tokenizer_ and _filters_.
        #
        # @example Analyze text with the _snowball_ analyzer
        #
        #     client.indices.analyze({:text => "The Quick Brown Jumping Fox", :analyzer => "snowball"})
        #
        # @example Analyze several texts with a custom tokenizer and filter chain
        #
        #     client.indices.analyze({:text      => ["Quick Brown", "Jumping Fox"],
        #                             :tokenizer => "whitespace",
        #                             :filter    => ["lowercase", "stop"]})
        #
        # @example Analyze HTML with custom tokenizer, token and character filters
        #
        #     client.indices.analyze({:text        => "The Quick <b>Brown</b> Jumping Fox",
        #                             :tokenizer   => "standard",
        #                             :filter      => "lowercase,stop",
        #                             :char_filter => "html_strip"})
        #
        # @example Send the whole request body, using the analyzer of an index field
        #
        #     client.indices.analyze({:index => "test", :body => {"field" => "title", "text" => "Quick Fox"}})
        #
        # The options from `:analyzer` to `:tokenizer` below are sent as fields of the request
        # body, so they cannot be combined with `:body` (raises ArgumentError).
        #
        # @option arguments [String] :index The name of the index to scope the operation
        # @option arguments [Hash] :body The whole request body
        # @option arguments [String] :analyzer The name of the analyzer to use
        # @option arguments [String,Array] :attributes Token attributes to output (use with `:explain`);
        #                                              an Array or a comma-separated String
        # @option arguments [String,Array] :char_filter Character filters, an Array or a comma-separated
        #                                               String. (Also available as `:char_filters`)
        # @option arguments [Boolean] :explain Whether to output further details (default: false)
        # @option arguments [String] :field Use the analyzer configured for this field
        #                                   (instead of passing the analyzer name)
        # @option arguments [String,Array] :filter Token filters, an Array or a comma-separated String.
        #                                          (Also available as `:filters` and `:token_filters`)
        # @option arguments [String] :normalizer The name of the normalizer to use
        # @option arguments [String,Array] :text The text, or an Array of texts, to analyze
        # @option arguments [String] :tokenizer The name of the tokenizer to use for the analysis
        # @option arguments [String] :format Format of the response
        #
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/operation/operation-indices-analyze
        #
        def analyze(arguments = {} of Symbol => String)
          arguments = arguments.dup
          index = arguments.delete(:index) || ""

          # The server reads the analyze definition from the body only.
          definition = {} of String => JSON::Any

          {:analyzer, :explain, :field, :normalizer, :text, :tokenizer}.each do |key|
            value = arguments.delete(key)
            definition[key.to_s] = JSON.parse(value.to_json) unless value.nil?
          end

          # List options, under their body field name. Aliases are appended to the same list.
          {
            "attributes"  => {:attributes},
            "char_filter" => {:char_filter, :char_filters},
            "filter"      => {:filter, :filters, :token_filters},
          }.each do |field, keys|
            items = [] of JSON::Any
            given = false

            keys.each do |key|
              value = arguments.delete(key)
              next if value.nil?

              given = true
              case value
              when String then value.split(',', remove_empty: true).each { |name| items << JSON::Any.new(name.strip) }
              when Array  then value.each { |item| items << JSON.parse(item.to_json) }
              else             items << JSON.parse(value.to_json)
              end
            end

            definition[field] = JSON::Any.new(items) if given
          end

          method = "GET"
          path = Utils.__pathify Utils.__listify(index.as(String)), "_analyze"

          params = Utils.__validate_and_extract_params arguments

          body = arguments.delete(:body)

          unless definition.empty?
            if body
              raise ArgumentError.new("Argument 'body' cannot be combined with: #{definition.keys.join(", ")}")
            end
            body = definition
          end

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
