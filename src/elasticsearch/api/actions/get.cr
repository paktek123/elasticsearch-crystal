module Elasticsearch
  module API
    module Actions
      # Return a specified document.
      #
      # The response contains full document, as stored in Elasticsearch, incl. `_source`, `_version`, etc.
      #
      # @example Get a document
      #
      #     client.get index: 'myindex', type: 'mytype', id: '1'
      #
      # @option arguments [String] :id The document ID (*Required*)
      # @option arguments [Number,List] :ignore The list of HTTP errors to ignore; only `404` supported at the moment
      # @option arguments [String] :index The name of the index (*Required*)
      # @option arguments [String] :type The type of the document; use `_all` to fetch the first document
      #                                  matching the ID across all types) (*Required*)
      # @option arguments [String] :preference Specify the node or shard the operation should be performed on
      #                                        (default: random)
      # @option arguments [Boolean] :realtime Specify whether to perform the operation in realtime or search mode
      # @option arguments [Boolean] :refresh Refresh the shard containing the document before performing the operation
      # @option arguments [String] :routing Specific routing value
      # @option arguments [Number] :version Explicit version number for concurrency control
      # @option arguments [String] :version_type Specific version type (options: internal, external, external_gte, force)
      # @option arguments [String] :_source Specify whether the _source field should be returned,
      #                                     or a list of fields to return
      # @option arguments [List] :stored_fields A comma-separated list of stored fields to return in the response
      # @option arguments [Boolean] :force_synthetic_source Use synthetic source, to test synthetic source behaviour
      # @option arguments [String] :_source_excludes A list of fields to exclude from the returned _source field
      # @option arguments [Boolean] :_source_exclude_vectors Exclude vectors from the returned _source
      # @option arguments [String] :_source_includes A list of fields to extract and return from the _source field
      #
      # @see http://elasticsearch.org/guide/reference/api/get/
      #
      def get(arguments = {} of Symbol => String)
        __get_response(arguments).body
      end

      # Same as `get`, but returns the full `Response` (status, headers, body, warnings).
      def get_with_meta(arguments = {} of Symbol => String) : Common::Response
        __get_response(arguments)
      end

      private def __get_response(arguments) : Common::Response
        if !arguments.has_key?(:id) || !arguments.has_key?(:index) || !arguments.has_key?(:id)
          raise ArgumentError.new("Required argument 'id' or 'index' or 'id' missing")
        end
        arguments[:type] ||= "_all"

        valid_params = [
          :force_synthetic_source,
          :preference,
          :realtime,
          :refresh,
          :routing,
          :_source,
          :_source_excludes,
          :_source_exclude_vectors,
          :_source_includes,
          :stored_fields,
          :version,
          :version_type,
        ]

        method = "GET"
        path = Utils.__pathify Utils.__escape(arguments[:index].as(String)),
          Utils.__escape(arguments[:type].as(String)),
          Utils.__escape(arguments[:id].as(String))

        params = Utils.__validate_and_extract_params arguments, valid_params
        body = nil

        perform_request(method, path, params, body)
      end
    end
  end
end
