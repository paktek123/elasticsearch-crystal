module Elasticsearch
  module API
    module Actions
      # Create a document. Fails with `Elasticsearch::ConflictError` when a document with
      # the same `:id` already exists.
      #
      # With `:id` this sends `PUT <index>/_create/<id>`. Without it, Elasticsearch generates
      # the ID (`POST <index>/_doc`).
      #
      # @example Create a document
      #
      #     client.create({:index => "myindex", :id => "1", :body => {"title" => "Test 1"}})
      #
      # @option arguments [String] :index The name of the index (*Required*)
      # @option arguments [String] :id Document ID (optional, will be auto-generated if missing)
      # @option arguments [Hash] :body The document (*Required*)
      # @option arguments [String] :type Ignored; Elasticsearch 8 and 9 have no mapping types
      # @option arguments [String] :op_type Only `create` is accepted, and it is implied
      #
      # Also accepts the query parameters of {Actions#index}, except `:if_seq_no` and `:if_primary_term`.
      #
      # @see https://www.elastic.co/docs/api/doc/elasticsearch/operation/operation-create
      #
      def create(arguments = {} of Symbol => String)
        Utils.__check_path_arguments(arguments, :index)
        Utils.__check_path_arguments(arguments, :id) if arguments[:id]?
        if !arguments[:index]? || !arguments[:body]?
          raise ArgumentError.new("Required argument 'index' or 'body' missing")
        end
        if (op_type = arguments[:op_type]?) && op_type.to_s != "create"
          raise ArgumentError.new("Argument 'op_type' must be 'create' for create")
        end

        valid_params = [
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
        path = Utils.__pathify Utils.__escape(arguments[:index].as(String)),
          id ? "_create" : "_doc",
          Utils.__escape(id || "")

        params = Utils.__validate_and_extract_params arguments, valid_params
        params.delete(:op_type)
        body = arguments[:body]

        perform_request(method, path, params, body, endpoint: "create").body
      end
    end
  end
end
