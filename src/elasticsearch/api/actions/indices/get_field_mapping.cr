module Elasticsearch
  module API
    module Indices
      module Actions
        # Return the mapping definition for specific field (or fields)
        #
        # @example Get mapping for a specific field across all indices
        #
        #     client.indices.get_field_mapping field: 'foo'
        #
        # @example Get mapping for a specific field in an index
        #
        #     client.indices.get_field_mapping index: 'foo', field: 'bar'
        #
        # @example Get mappings for multiple fields in an index
        #
        #     client.indices.get_field_mapping index: 'foo', field: ['bar', 'bam']
        #
        # @option arguments [List] :index A comma-separated list of index names; all indices when omitted
        # @option arguments [List] :type  A comma-separated list of document types
        # @option arguments [List] :fields A comma-separated list of fields, as a String or an Array
        #                                  (*Required*, unless `:field` is given)
        # @option arguments [List] :field Alias of `:fields`
        # @option arguments [Boolean] :include_defaults Whether default mapping values should be returned as well
        # @option arguments [Boolean] :allow_no_indices Whether to ignore if a wildcard indices expression resolves into
        #                                               no concrete indices. (This includes `_all` string or when no
        #                                               indices have been specified)
        # @option arguments [String] :expand_wildcards Whether to expand wildcard expression to concrete indices that
        #                                              are open, closed or both. (options: open, closed)
        # @option arguments [Boolean] :ignore_unavailable Whether specified concrete indices should be ignored when
        #                                                 unavailable (missing, closed, etc)
        #
        # @see http://www.elasticsearch.org/guide/en/elasticsearch/reference/current/indices-get-field-mapping.html
        #
        def get_field_mapping(arguments = {} of Symbol => String)
          Utils.__check_optional_index(arguments)
          arguments = arguments.dup

          field = arguments.delete(:field)
          fields = arguments.delete(:fields)
          names = Utils.__list_argument(field || fields)

          if names.empty?
            raise ArgumentError.new("Required argument 'fields' or 'field' missing")
          end

          if arguments.has_key?(:type) && !arguments.has_key?(:index)
            raise ArgumentError.new("Required argument 'index' missing")
          end

          valid_params = [
            :include_defaults,
            :ignore_unavailable,
            :allow_no_indices,
            :expand_wildcards,
          ]

          # A given :type still fails, as before; see issue #13.
          type = arguments.has_key?(:type) ? nil : ""

          method = "GET"
          path = Utils.__pathify(
            Utils.__listify(Utils.__list_argument(arguments[:index]?)),
            "_mapping",
            Utils.__listify(type.as(String)),
            "field",
            Utils.__listify(names)
          )
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
