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
    # fail with a 409 item error). A data stream target needs `op_type: "create"`,
    # which is not detected. `chunk_size` is the number of documents per bulk
    # request and, up to 10,000, per scroll page. `scroll` has to cover the time
    # spent writing one page.
    #
    # Vector fields are copied: Elasticsearch 9.2+ leaves them out of `_source` by
    # default, so `_source.exclude_vectors: false` is sent when the source cluster
    # (`client.info`) is 9.1+ or serverless. If `info` does not tell (e.g. the API key
    # lacks the `monitor` privilege), it is sent too, and dropped if the server rejects
    # it as unknown. The `_inference_fields` of `semantic_text` fields are not copied,
    # so the target runs inference again, as `_reindex` does by default.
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

      index_names(source_index)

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
        send_exclude_vectors = supports_exclude_vectors? != false
        begin
          copy(send_exclude_vectors) { |action| yield action }
        rescue ex : Elasticsearch::BadRequestError
          # Only reachable when `info` did not tell the version. The first search is
          # rejected, so no document has been yielded yet.
          raise ex unless send_exclude_vectors && ex.body.to_s.includes?("in [exclude_vectors]")
          copy(false) { |action| yield action }
        end
      end

      private def copy(include_vectors : Bool, & : BulkAction ->) : Nil
        source_option = include_vectors ? {"exclude_vectors" => false} : nil
        Helpers.scan(@client, @index, @query, @size, @scroll, _source: source_option) do |hit|
          source = hit["_source"]?
          raise ArgumentError.new("Cannot reindex a document without _source") unless source
          # Returned along with the vectors by 9.2+; the target computes its own.
          source.as_h.delete("_inference_fields") if include_vectors
          routing = hit["_routing"]?.try(&.as_s) if @preserve_routing
          yield BulkAction.new(@op, id: hit["_id"].as_s, source: source, routing: routing)
        end
      end

      # Whether the source cluster knows `_source.exclude_vectors` (9.1+ and serverless),
      # nil when `info` does not tell.
      private def supports_exclude_vectors? : Bool?
        info = @client.info.as?(JSON::Any)
        return unless version = info.try(&.as_h?).try(&.["version"]?).try(&.as_h?)
        # The version number of serverless is only there for compatibility.
        return true if version["build_flavor"]?.try(&.as_s?) == "serverless"
        return unless number = version["number"]?.try(&.as_s?)
        parts = number.split('.')
        return unless (major = parts[0].to_i?) && (minor = parts[1]?.try(&.to_i?))
        {major, minor} >= {9, 1}
      rescue Elasticsearch::ApiError
        nil
      end
    end
  end
end
