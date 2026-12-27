module Elasticsearch
  module API
    module Actions
      # Return true if the specified document exists, false otherwise.
      #
      # @example
      #
      #     client.exists({:index => "myindex", :id => "1"})
      #
      # @option arguments [String] :id The document ID (*Required*)
      # @option arguments [String] :index The name of the index (*Required*)
      # @option arguments [String] :type The type of the document (optional, default `_doc`)
      # @option arguments [List] :stored_fields A comma-separated list of stored fields to return in the response
      # @option arguments [String] :preference Specify the node or shard the operation should be performed on (default: random)
      # @option arguments [Boolean] :realtime Specify whether to perform the operation in realtime or search mode
      # @option arguments [Boolean] :refresh Refresh the shard containing the document before performing the operation
      # @option arguments [String] :routing Specific routing value
      # @option arguments [List] :_source True or false to return the _source field or not, or a list of fields to return
      # @option arguments [Number] :version Explicit version number for concurrency control
      # @option arguments [String] :version_type Specific version type (options: internal, external, external_gte, force)
      # @option arguments [String] :_source_excludes A list of fields to exclude from the returned _source field
      # @option arguments [String] :_source_includes A list of fields to extract and return from the _source field

      #
      # @see http://elasticsearch.org/guide/reference/api/get/
      #
      def exists(arguments = {} of Symbol => String)
        Utils.__check_path_arguments(arguments, :id, :index)
        if !arguments.has_key?(:id) || !arguments.has_key?(:index)
          raise ArgumentError.new("Required argument 'id' or 'index' missing")
        end
        type = (arguments[:type]? || "_doc").as(String)

        valid_params = [
          :preference,
          :realtime,
          :refresh,
          :routing,
          :_source,
          :_source_excludes,
          :_source_includes,
          :stored_fields,
          :version,
          :version_type,
        ]

        method = "HEAD"
        path = Utils.__pathify Utils.__escape(arguments[:index].as(String)),
          Utils.__escape(type),
          Utils.__escape(arguments[:id].as(String))

        params = Utils.__validate_and_extract_params arguments, valid_params
        body = nil

        begin
          perform_request(method, path, params, body).status == 200
        rescue Elasticsearch::NotFoundError
          false
        end
      end
    end
  end
end
