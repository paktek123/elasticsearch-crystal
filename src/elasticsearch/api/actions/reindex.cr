module Elasticsearch
  module API
    module Actions
      # Copy documents from one index to another, optionally transforming them.
      #
      # @example Reindex synchronously
      #
      #     client.reindex({:body => {"source" => {"index" => "src"}, "dest" => {"index" => "dst"}}})
      #
      # @option arguments [Hash] :body The reindex definition: source, dest, script, etc. (*Required*)
      # @option arguments [Boolean] :refresh Should the affected indexes be refreshed?
      # @option arguments [Number] :requests_per_second The throttle for this request in sub-requests per second. -1 means no throttle.
      # @option arguments [Time] :scroll Control how long to keep the search context alive
      # @option arguments [Number|String] :slices The number of slices this task should be divided into, or `auto`
      # @option arguments [Time] :timeout Time each individual bulk request should wait for shards that are unavailable.
      # @option arguments [String] :wait_for_active_shards Sets the number of shard copies that must be active before proceeding
      # @option arguments [Boolean] :wait_for_completion Should the request block until the reindex is complete (default: true)
      # @option arguments [Boolean] :require_alias Whether the destination must be an index alias
      # @option arguments [Number] :max_docs Maximum number of documents to process
      #
      # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/docs-reindex.html
      #
      def reindex(arguments = {} of Symbol => String)
        if !arguments.has_key?(:body)
          raise ArgumentError.new("Required argument 'body' missing")
        end

        valid_params = [
          :refresh,
          :requests_per_second,
          :scroll,
          :slices,
          :timeout,
          :wait_for_active_shards,
          :wait_for_completion,
          :require_alias,
          :max_docs,
        ]

        method = "POST"
        path = "_reindex"
        params = Utils.__validate_and_extract_params arguments, valid_params
        body = arguments[:body]

        perform_request(method, path, params, body).body
      end
    end
  end
end
