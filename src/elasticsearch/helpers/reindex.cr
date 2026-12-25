require "./bulk"
require "./search"

module Elasticsearch
  module Helpers
    # Copies the documents of `source_index` matching `query` (all when nil) to
    # `target_index`, on `target_client` if given (another cluster) or on `client`.
    # It reads with `scan` and writes with `BulkIndexer`, so the copy happens in this
    # process and needs no `reindex.remote.whitelist`, unlike the `_reindex` API.
    #
    # `query` is a query clause such as `{"term" => {"a" => "b"}}`, not a whole search body.
    # Each document keeps its `_id` and, unless `preserve_routing` is false, its routing.
    # Mappings and settings are not copied, so create the target index first.
    # `op_type` is `"index"` (the default, overwrites) or `"create"` (existing ids
    # fail with a 409 item error). `chunk_size` is the number of documents per bulk
    # request and, up to 10,000, per scroll page. `scroll` has to cover the time
    # spent writing one page.
    #
    # Failures behave as in `BulkIndexer#run`: by default the first chunk with a failed
    # item raises `BulkIndexError`; with `raise_on_error: false` the copy goes on and
    # the failed items are returned in `errors`. A failed request or shard (`ScanError`)
    # always raises. The copy is not atomic: documents already written stay written.
    # The scroll is cleared in every case.
    #
    # Raises `ArgumentError` for invalid arguments, or for a hit without `_source`.
    #
    # ```
    # result = Elasticsearch::Helpers.reindex(client, "logs", "logs-copy", target_client: other)
    # result.success_count
    # ```
    def self.reindex(client : Elasticsearch::API::Client, source_index : String | Array(String),
                     target_index : String, *, query = nil,
                     target_client : Elasticsearch::API::Client? = nil, chunk_size : Int32 = 500,
                     scroll : String = "5m", op_type : String? = nil, preserve_routing : Bool = true,
                     raise_on_error : Bool = true, max_retries : Int32 = 0) : BulkResult
      op = op_type || "index"
      raise ArgumentError.new("Argument 'op_type' must be index or create") unless {"index", "create"}.includes?(op)
      raise ArgumentError.new("Argument 'chunk_size' must be positive") unless chunk_size > 0
      raise ArgumentError.new("Required argument 'target_index' is empty") if target_index.blank?

      actions = ReindexActions.new(client, source_index, query, Math.min(chunk_size, 10_000),
        scroll, op, preserve_routing)
      BulkIndexer.new(target_client || client, index: target_index, chunk_size: chunk_size,
        raise_on_error: raise_on_error, max_retries: max_retries).run(actions)
    end

    # The hits of a scroll as bulk actions, produced lazily so that only a chunk is held.
    private struct ReindexActions(Q)
      include Enumerable(BulkAction)

      def initialize(@client : Elasticsearch::API::Client, @index : String | Array(String), @query : Q,
                     @size : Int32, @scroll : String, @op : String, @preserve_routing : Bool)
      end

      def each(& : BulkAction ->) : Nil
        Helpers.scan(@client, @index, @query, @size, @scroll) do |hit|
          source = hit["_source"]?
          raise ArgumentError.new("Cannot reindex a document without _source") unless source
          routing = hit["_routing"]?.try(&.as_s) if @preserve_routing
          yield BulkAction.new(@op, id: hit["_id"].as_s, source: source, routing: routing)
        end
      end
    end
  end
end
