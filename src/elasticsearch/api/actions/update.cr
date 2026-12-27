module Elasticsearch
  module API
    module Actions
      # Update a document without sending the whole document in the request ("partial update").
      #
      # Send either a partial document (`doc` ) which will be deeply merged into an existing document,
      # or a `script`, which will update the document content, in the `:body` argument.
      #
      # The partial update operation allows you to limit the amount of data you send over the wire and
      # reduces the chance of failed updates due to conflict.
      #
      # Specify the `:version` and `:retry_on_conflict` arguments to balance convenience and consistency.
      #
      # @example Update document _title_ using partial `doc`-ument
      #
      #     client.update index: 'myindex', type: 'mytype', id: '1',
      #                   body: { doc: { title: 'Updated' } }
      #
      # @example Add a tag to document `tags` property using a `script`
      #
      #     client.update index: 'myindex', type: 'mytype', id: '1',
      #                   body: { script: 'ctx._source.tags += tag', params: { tag: 'x' } }
      #
      # @example Increment a document counter by 1 _or_ initialize it, when the document does not exist
      #
      #     client.update index: 'myindex', type: 'mytype', id: '666',
      #                   body: { script: 'ctx._source.counter += 1', upsert: { counter: 1 } }
      #
      # @example Delete a document if it's tagged "to-delete"
      #
      #     client.update index: 'myindex', type: 'mytype', id: '1',
      #                   body: { script: 'ctx._source.tags.contains(tag) ? ctx.op = "delete" : ctx.op = "none"',
      #                           params: { tag: 'to-delete' } }
      #
      # @option arguments [String] :id Document ID (*Required*)
      # @option arguments [Number,List] :ignore The list of HTTP errors to ignore; only `404` supported at the moment
      # @option arguments [String] :index The name of the index (*Required*)
      # @option arguments [String] :type The type of the document (*Required*)
      # @option arguments [Hash] :body The request definition using either `script` or partial `doc` (*Required*)
      # @option arguments [String] :lang The script language (default: mvel)
      # @option arguments [Boolean] :refresh Refresh the index after performing the operation
      # @option arguments [Number] :retry_on_conflict Specify how many times should the operation be retried
      #                                               when a conflict occurs (default: 0)
      # @option arguments [String] :routing Specific routing value
      # @option arguments [String] :_source Specify whether the _source field should be returned,
      #                                     or a list of fields to return
      # @option arguments [Time] :timeout Explicit operation timeout
      # @option arguments [Number] :if_primary_term Only perform the operation if the document has this primary term
      # @option arguments [Number] :if_seq_no Only perform the operation if the document has this sequence number
      # @option arguments [Boolean] :include_source_on_error Include the document source in parsing error messages
      # @option arguments [Boolean] :require_alias Require the target to be an index alias
      # @option arguments [String] :_source_excludes A list of fields to exclude from the returned _source field
      # @option arguments [String] :_source_includes A list of fields to extract and return from the _source field
      # @option arguments [String] :wait_for_active_shards Number of shard copies that must be active before the operation
      #
      # @since 0.20
      #
      # @see http://elasticsearch.org/guide/reference/api/update/
      #
      def update(arguments = {} of Symbol => String)
        Utils.__check_path_arguments(arguments, :id, :index)
        if !arguments.has_key?(:index) || !arguments.has_key?(:id)
          raise ArgumentError.new("Required argument 'index' or 'id' missing")
        end

        valid_params = [
          :if_primary_term,
          :if_seq_no,
          :include_source_on_error,
          :lang,
          :refresh,
          :require_alias,
          :retry_on_conflict,
          :routing,
          :_source,
          :_source_excludes,
          :_source_includes,
          :timeout,
          :wait_for_active_shards,
        ]

        method = "POST"
        # ES 8+ has no mapping types: POST <index>/_update/<id>
        path = Utils.__pathify Utils.__escape(arguments[:index].as(String)),
          "_update",
          Utils.__escape(arguments[:id].as(String))

        params = Utils.__validate_and_extract_params arguments, valid_params
        body = arguments[:body]

        perform_request(method, path, params, body).body
      end
    end
  end
end
