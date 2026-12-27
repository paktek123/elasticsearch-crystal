module Elasticsearch
  module API
    module Actions
      # Delete a single document.
      #
      # @example Delete a document
      #
      #     client.delete({:index => "myindex", :id => "1"})
      #
      # @example Delete a document with specific routing
      #
      #     client.delete({:index => "myindex", :id => "1", :routing => "abc123"})
      #
      # @option arguments [String] :id The document ID (*Required*)
      # @option arguments [Number,List] :ignore The list of HTTP errors to ignore; only `404` supported at the moment
      # @option arguments [String] :index The name of the index (*Required*)
      # @option arguments [String] :type The type of the document (optional, default `_doc`)
      # @option arguments [Boolean] :refresh Refresh the index after performing the operation
      # @option arguments [String] :routing Specific routing value
      # @option arguments [Time] :timeout Explicit operation timeout
      # @option arguments [Number] :version Explicit version number for concurrency control
      # @option arguments [String] :version_type Specific version type (options: internal, external, external_gte, force)
      # @option arguments [Number] :if_primary_term Only perform the operation if the document has this primary term
      # @option arguments [Number] :if_seq_no Only perform the operation if the document has this sequence number
      # @option arguments [String] :wait_for_active_shards Number of shard copies that must be active before the operation
      #
      # @see http://elasticsearch.org/guide/reference/api/delete/
      #
      def delete(arguments = {} of Symbol => String)
        Utils.__check_path_arguments(arguments, :id, :index)
        if !arguments.has_key?(:index) || !arguments.has_key?(:id)
          raise ArgumentError.new("Required argument 'index' or 'id' missing")
        end
        type = (arguments[:type]? || "_doc").as(String)

        valid_params = [
          :if_primary_term,
          :if_seq_no,
          :refresh,
          :routing,
          :timeout,
          :version,
          :version_type,
          :wait_for_active_shards,
        ]

        method = "DELETE"
        path = Utils.__pathify Utils.__escape(arguments[:index].as(String)),
          Utils.__escape(type),
          Utils.__escape(arguments[:id].as(String))

        params = Utils.__validate_and_extract_params arguments, valid_params
        body = nil

        perform_request(method, path, params, body).body
      end
    end
  end
end
