module Elasticsearch
  module API
    module Indices
      module Actions
        # Create or update mapping.
        #
        # Pass the mapping definition(s) in the `:body` argument.
        #
        # @example Create or update a mapping for a specific document type
        #
        #     client.indices.put_mapping index: 'myindex', type: 'mytype', body: {
        #       mytype: {
        #         properties: {
        #           title: { type: 'string', analyzer: 'snowball' }
        #         }
        #       }
        #     }
        #
        # @example Update the mapping for a specific type in all indices
        #
        #     client.indices.put_mapping type: 'mytype', body: {
        #       mytype: {
        #         dynamic: 'strict'
        #       }
        #     }
        #
        # @option arguments [Hash] :body The mapping definition (*Required*)
        # @option arguments [List] :index A comma-separated list of index names; use `_all` or omit to
        #                                 update the mapping for all indices
        # @option arguments [String] :type The name of the document type (optional, removed in ES 8)
        # @option arguments [Boolean] :allow_no_indices Whether to ignore if a wildcard indices expression resolves into
        #                                               no concrete indices. (This includes `_all` string or when no
        #                                               indices have been specified)
        # @option arguments [String] :expand_wildcards Whether to expand wildcard expression to concrete indices that
        #                                              are open, closed or both. (options: open, closed)
        # @option arguments [Boolean] :ignore_unavailable Whether specified concrete indices should be ignored when
        #                                                 unavailable (missing, closed, etc)
        # @option arguments [Time] :timeout Explicit operation timeout
        # @option arguments [Boolean] :master_timeout Timeout for connection to master
        # @option arguments [Boolean] :write_index_only Apply the mapping only to the current write index
        #
        # @see http://www.elasticsearch.org/guide/reference/api/admin-indices-put-mapping/
        #
        def put_mapping(arguments = {} of Symbol => String)
          Utils.__check_path_arguments(arguments, :index)
          arguments = arguments.dup

          if !arguments.has_key?(:body)
            raise ArgumentError.new("Required argument 'body' missing")
          end

          # Mapping types are gone in ES 8+: `type` is optional and only used when given.
          if !arguments.has_key?(:type)
            arguments[:type] = ""
          end

          valid_params = [
            :ignore_unavailable,
            :allow_no_indices,
            :expand_wildcards,
            :master_timeout,
            :timeout,
            :write_index_only,
          ]

          method = "PUT"
          path = Utils.__pathify Utils.__listify((arguments[:index]? || "").as(String)), "_mapping", Utils.__escape(arguments[:type].as(String))

          params = Utils.__validate_and_extract_params arguments, valid_params, [:type]
          body = arguments[:body]

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
