module Elasticsearch
  module API
    module Actions
      # Perform multiple index, delete or update operations in a single request.
      #
      # Supports various different formats of the payload: Array of Strings, Header/Data pairs,
      # or the conveniency "combined" format where data is passed along with the header
      # in a single item in a custom `:data` key.
      #
      # The body is always sent as NDJSON (`Content-Type: application/x-ndjson`): each action
      # and source is JSON-encoded onto its own line, and the body ends with a newline.
      # A pre-serialised NDJSON `String` body is sent unchanged.
      #
      # @example Perform three operations in a single request, passing actions and data as an array of hashes
      #
      #     client.bulk({:index => "myindex", :body => [
      #       { "index"  => { "_id" => "1" } },
      #       { "title" => "foo" },
      #       { "update" => { "_id" => "2" } },
      #       { "doc" => { "title" => "bar" } },
      #       { "delete" => { "_id" => "3" } },
      #     ]})
      #
      # @example Perform the same operations, passing data in the `data` key of the action
      #
      #     client.bulk({:index => "myindex", :body => [
      #       { "index"  => { "_id" => "1", "data" => { "title" => "foo" } } },
      #       { "update" => { "_id" => "2", "data" => { "doc" => { "title" => "bar" } } } },
      #       { "delete" => { "_id" => "3" } },
      #     ]})
      #
      # @option arguments [String] :index Default index for items which don't provide one
      # @option arguments [String] :type (Deprecated: mapping types were removed in 8.x) Default document type for items which don't provide one
      # @option arguments [Hash] :body The operation definition and data (action-data pairs), separated by newlines (*Required*)
      # @option arguments [String] :wait_for_active_shards Sets the number of shard copies that must be active before proceeding with the bulk operation. Defaults to 1, meaning the primary shard only. Set to `all` for all shard copies, otherwise set to any non-negative value less than or equal to the total number of copies for the shard (number of replicas + 1)
      # @option arguments [String] :refresh If `true` then refresh the effected shards to make this operation visible to search, if `wait_for` then wait for a refresh to make this operation visible to search, if `false` (the default) then do nothing with refreshes. (options: true, false, wait_for)
      # @option arguments [String] :routing Specific routing value
      # @option arguments [Time] :timeout Explicit operation timeout
      # @option arguments [String] :type (Deprecated: mapping types were removed in 8.x) Default document type for items which don't provide one
      # @option arguments [List] :_source True or false to return the _source field or not, or default list of fields to return, can be overridden on each sub-request
      # @option arguments [String] :pipeline The pipeline ID to preprocess incoming documents with
      # @option arguments [Boolean] :include_source_on_error Include the document source in parsing error messages
      # @option arguments [Boolean] :list_executed_pipelines Include the executed ingest pipelines in the response
      # @option arguments [Boolean] :require_alias Require the target to be an index alias
      # @option arguments [Boolean] :require_data_stream Require the target to be a data stream
      # @option arguments [String] :_source_excludes A list of fields to exclude from the returned _source field
      # @option arguments [String] :_source_includes A list of fields to extract and return from the _source field
      #
      # @return [Hash] Deserialized Elasticsearch response
      #
      # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/docs-bulk.html
      #
      def bulk(arguments = {} of Symbol => String)
        __bulk_response(arguments).body
      end

      # Same as `bulk`, but returns the full `Response` (status, headers, body, warnings).
      def bulk_with_meta(arguments = {} of Symbol => String) : Common::Response
        __bulk_response(arguments)
      end

      private def __bulk_response(arguments) : Common::Response
        arguments = arguments.clone

        type = arguments.delete(:type) || ""
        index = arguments.delete(:index) || ""

        valid_params = [
          :include_source_on_error,
          :list_executed_pipelines,
          :pipeline,
          :refresh,
          :require_alias,
          :require_data_stream,
          :routing,
          :_source,
          :_source_excludes,
          :_source_includes,
          :timeout,
          :wait_for_active_shards,
        ]

        method = "POST"
        path = Utils.__pathify Utils.__escape(index), Utils.__escape(type), "_bulk"

        params = Utils.__validate_and_extract_params arguments, valid_params
        body = arguments[:body]

        payload = case body
                  when String, Array then Utils.__bulkify(body)
                  else                    raise ArgumentError.new("bulk :body must be an Array of actions/sources or an NDJSON String, got #{body.class}")
                  end

        perform_request(method, path, params, payload, ndjson: true)
      end
    end
  end
end
