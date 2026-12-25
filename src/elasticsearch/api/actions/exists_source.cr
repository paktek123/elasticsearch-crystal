module Elasticsearch
  module API
    module Actions
      # Return true if the `_source` of the specified document exists, false otherwise.
      #
      # A document source is not available if it is disabled in the mapping.
      #
      # @example
      #
      #     client.exists_source({:index => "myindex", :id => "1"})
      #
      # @option arguments [String] :id The document ID (*Required*)
      # @option arguments [String] :index The name of the index (*Required*)
      # @option arguments [String] :preference Specify the node or shard the operation should be performed on
      # @option arguments [Boolean] :realtime Specify whether to perform the operation in realtime or search mode
      # @option arguments [Boolean] :refresh Refresh the shard containing the document before performing the operation
      # @option arguments [String] :routing Specific routing value
      # @option arguments [List] :_source True or false to return the _source field or not, or a list of fields to return
      # @option arguments [List] :_source_excludes A list of fields to exclude from the returned _source field
      # @option arguments [List] :_source_includes A list of fields to extract and return from the _source field
      # @option arguments [Number] :version Explicit version number for concurrency control
      # @option arguments [String] :version_type Specific version type (options: internal, external, external_gte)
      #
      # @see https://www.elastic.co/docs/api/doc/elasticsearch/operation/operation-exists-source
      #
      def exists_source(arguments = {} of Symbol => String)
        if !arguments.has_key?(:id) || !arguments.has_key?(:index)
          raise ArgumentError.new("Required argument 'id' or 'index' missing")
        end

        valid_params = [
          :preference,
          :realtime,
          :refresh,
          :routing,
          :_source,
          :_source_excludes,
          :_source_includes,
          :version,
          :version_type,
        ]

        method = "HEAD"
        path = Utils.__pathify Utils.__path_segment(arguments[:index], "index"),
          "_source",
          Utils.__path_segment(arguments[:id], "id")

        validated = Utils.__validate_and_extract_params arguments, valid_params
        # A separate hash: writing back would have to match the caller's value type.
        params = {} of Symbol => String
        validated.each { |key, value| params[key] = value.is_a?(Array) ? value.join(",") : value.to_s }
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
