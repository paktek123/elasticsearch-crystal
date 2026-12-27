module Elasticsearch
  module API
    module Actions
      # Create or update a document.
      #
      # The `index` API will either _create_ a new document, or _update_ an existing one, when a document `:id`
      # is passed. When creating a document, an ID will be auto-generated, when it's not passed as an argument.
      #
      # You can specifically enforce the _create_ operation by setting the `op_type` argument to `create`, or
      # by using the {Actions#create} method.
      #
      # Optimistic concurrency control is performed, when the `version` argument is specified. By default,
      # no version checks are performed.
      #
      # By default, the document will be available for {Actions#get} immediately, for {Actions#search} only
      # after an index refresh operation has been performed (either automatically or manually).
      #
      # @example Create or update the document `1` in `myindex`
      #
      #     client.index({:index => "myindex", :id => "1", :body => {"title" => "Test 1"}})
      #
      # @example Index a document and let Elasticsearch generate the ID (`POST myindex/_doc`)
      #
      #     client.index({:index => "myindex", :body => {"title" => "Test 1"}})
      #
      # @example Refresh the index after the operation (useful e.g. in integration tests)
      #
      #     client.index({:index => "myindex", :id => "1", :body => {"title" => "TEST"}, :refresh => true})
      #     client.search({:index => "myindex", :q => "title:test"})
      #
      # @option arguments [String] :id Document ID (optional, will be auto-generated if missing)
      # @option arguments [String] :index The name of the index (*Required*)
      # @option arguments [String] :type The type of the document (optional, default `_doc`)
      # @option arguments [Hash] :body The document (*Required*)
      # @option arguments [String] :op_type Explicit operation type (options: index, create)
      # @option arguments [Boolean] :refresh Refresh the index after performing the operation
      # @option arguments [String] :routing Specific routing value
      # @option arguments [Time] :timeout Explicit operation timeout
      # @option arguments [Number] :version Explicit version number for concurrency control
      # @option arguments [String] :version_type Specific version type (options: internal, external, external_gte, force)
      # @option arguments [Number] :if_primary_term Only perform the operation if the document has this primary term
      # @option arguments [Number] :if_seq_no Only perform the operation if the document has this sequence number
      # @option arguments [Boolean] :include_source_on_error Include the document source in parsing error messages
      # @option arguments [String] :pipeline The ingest pipeline ID to preprocess the document with
      # @option arguments [Boolean] :require_alias Require the target to be an index alias
      # @option arguments [Boolean] :require_data_stream Require the target to be a data stream
      # @option arguments [String] :wait_for_active_shards Number of shard copies that must be active before the operation
      #
      # @see http://elasticsearch.org/guide/reference/api/index_/
      #
      def index(arguments = {} of Symbol => String)
        __index_response(arguments).body
      end

      # Same as `index`, but returns the full `Response` (status, headers, body, warnings).
      def index_with_meta(arguments = {} of Symbol => String) : Common::Response
        __index_response(arguments)
      end

      private def __index_response(arguments) : Common::Response
        Utils.__check_path_arguments(arguments, :index)
        Utils.__check_path_arguments(arguments, :id) if arguments[:id]?
        if !arguments.has_key?(:index) || !arguments[:body]?
          raise ArgumentError.new("Required argument 'index' or 'body' missing")
        end

        valid_params = [
          :if_primary_term,
          :if_seq_no,
          :include_source_on_error,
          :op_type,
          :pipeline,
          :refresh,
          :require_alias,
          :require_data_stream,
          :routing,
          :timeout,
          :version,
          :version_type,
          :wait_for_active_shards,
        ]

        id = arguments[:id]?
        method = id ? "PUT" : "POST"
        type = (arguments[:type]? || "_doc").as(String)
        path = Utils.__pathify Utils.__escape(arguments[:index].as(String)),
          Utils.__escape(type),
          Utils.__escape(id || "")

        params = Utils.__validate_and_extract_params arguments, valid_params
        body = arguments[:body]

        perform_request(method, path, params, body, endpoint: "index")
      end
    end
  end
end
