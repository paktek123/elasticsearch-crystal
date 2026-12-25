module Elasticsearch
  module API
    module Actions
      # Create a document.
      #
      # Enforce the _create_ operation when indexing a document --
      # the operation will return an error when the document already exists.
      #
      # @example Create a document
      #
      #     client.create index: 'myindex',
      #                   type: 'mytype',
      #                   id: '1',
      #                   body: {
      #                    title: 'Test 1',
      #                    tags: ['y', 'z'],
      #                    published: true,
      #                    published_at: Time.now.utc.iso8601,
      #                    counter: 1
      #                   }
      #
      # Takes the arguments of {Actions#index}, except `:if_seq_no` and `:if_primary_term`.
      # This method does not set `:op_type` itself; pass `:op_type => "create"` to fail
      # when the document already exists.
      #
      # @see http://elasticsearch.org/guide/reference/api/index_/
      #
      def create(arguments = {} of Symbol => String)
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
        Utils.__validate_and_extract_params arguments, valid_params

        __index_response(arguments, "create").body
      end
    end
  end
end
