require "json"

require "../api/namespace/common"

module Elasticsearch
  module Helpers
    # Raised by `scan` when a response reports failed shards, as its hits are incomplete.
    class ScanError < Elasticsearch::Error
    end

    # Iterates over every hit of a search, using a point in time (PIT) and `search_after`
    # (Elasticsearch 7.12+, which added the `_shard_doc` sort).
    #
    # The PIT is opened on the first `next` and closed once the hits are exhausted or a
    # request fails. Call `close` if you stop early, otherwise it lives until `keep_alive`
    # expires. Not safe to share between fibers.
    class PitHitIterator
      include Iterator(JSON::Any)

      # The id of the latest PIT, nil before the first `next`.
      getter pit_id : String?

      @buffer = Deque(JSON::Any).new
      @search_after : JSON::Any?
      @closed = false

      def initialize(@client : Elasticsearch::API::Client, @index : String | Array(String),
                     query = nil, @size : Int32 = 1000, @keep_alive : String = "1m", sort : Array? = nil)
        raise ArgumentError.new("Argument 'size' must be positive") unless @size > 0
        @query = query.nil? ? nil : JSON.parse(query.to_json)
        clauses = sort ? JSON.parse(sort.to_json).as_a : [] of JSON::Any
        unless clauses.any? { |c| c.as_s? == "_shard_doc" || c.as_h?.try(&.has_key?("_shard_doc")) }
          clauses << JSON.parse(%({"_shard_doc":"asc"}))
        end
        @sort = JSON::Any.new(clauses)
      end

      def next
        fetch if @buffer.empty? && !@closed
        @buffer.shift? || stop
      end

      # Closes the PIT and ends the iteration. Safe to call more than once. A failure to
      # close is only logged, so that it never hides an earlier error.
      def close : Nil
        @closed = true
        @buffer.clear
        return unless id = @pit_id
        @pit_id = nil
        @client.close_point_in_time({:body => {"id" => id}})
      rescue ex
        Elasticsearch::Log.warn { "Failed to close point in time: #{ex.class}" }
      end

      private def fetch : Nil
        id = @pit_id ||= @client.open_point_in_time({:index => @index, :keep_alive => @keep_alive}).as(JSON::Any)["id"].as_s

        body = {
          "size" => JSON::Any.new(@size.to_i64),
          "pit"  => JSON.parse({"id" => id, "keep_alive" => @keep_alive}.to_json),
          "sort" => @sort,
          # The total is never exposed, and not counting it makes each page cheaper.
          "track_total_hits" => JSON::Any.new(false),
        }
        if query = @query
          body["query"] = query
        end
        if after = @search_after
          body["search_after"] = after
        end

        # Partial results would silently skip documents, so shard failures must raise.
        response = @client.search({:body => body, :allow_partial_search_results => false}).as(JSON::Any)
        @pit_id = response["pit_id"]?.try(&.as_s) || id

        hits = response["hits"]["hits"].as_a
        return close if hits.empty?
        @search_after = hits.last["sort"]
        @buffer.concat(hits)
      rescue ex
        close
        raise ex
      end
    end

    # Returns a lazy `Iterator` over every hit matching `query` (all documents when nil).
    # `sort` is an optional array of sort clauses; a `_shard_doc` tiebreaker is added.
    # See `PitHitIterator` for when the point in time is closed.
    def self.each_hit(client : Elasticsearch::API::Client, index : String | Array(String), query = nil,
                      size : Int32 = 1000, keep_alive : String = "1m", sort : Array? = nil) : PitHitIterator
      PitHitIterator.new(client, index, query, size, keep_alive, sort)
    end

    # Yields every hit matching `query`. The point in time is always closed, also when
    # the block raises or breaks.
    #
    # ```
    # Elasticsearch::Helpers.each_hit(client, index: "my_index") do |hit|
    #   puts hit["_id"]
    # end
    # ```
    def self.each_hit(client : Elasticsearch::API::Client, index : String | Array(String), query = nil,
                      size : Int32 = 1000, keep_alive : String = "1m", sort : Array? = nil, & : JSON::Any ->) : Nil
      hits = each_hit(client, index, query, size, keep_alive, sort)
      begin
        hits.each { |hit| yield hit }
      ensure
        hits.close
      end
    end

    # Scroll-based alternative to `each_hit`, for clusters or cases where a point in time
    # cannot be used. Yields every hit in `_doc` order and always clears the scroll.
    # `_source` is sent as the `_source` option of the search body, e.g. `false`, a list
    # of fields or `{"excludes" => ["a"]}`; nothing is sent when it is nil.
    # Raises `ArgumentError` when `index` names no index, and `ScanError` when a shard fails.
    def self.scan(client : Elasticsearch::API::Client, index : String | Array(String), query = nil,
                  size : Int32 = 1000, scroll : String = "1m", *, _source = nil, & : JSON::Any ->) : Nil
      raise ArgumentError.new("Argument 'size' must be positive") unless size > 0
      body = {"sort" => JSON.parse(%(["_doc"]))}
      body["query"] = JSON.parse(query.to_json) unless query.nil?
      body["_source"] = JSON.parse(_source.to_json) unless _source.nil?
      names = index_names(index)
      scroll_id = nil
      begin
        response = client.search({:index => names.join(","), :scroll => scroll, :size => size,
                                  :allow_partial_search_results => false, :body => body}).as(JSON::Any)
        loop do
          scroll_id = response["_scroll_id"]?.try(&.as_s) || scroll_id
          # A scroll page does not fail when only some shards do, so check every response.
          if (shards = response["_shards"]?) && (failed = shards["failed"].as_i) > 0
            raise ScanError.new("Scroll failed on #{failed} of #{shards["total"]} shards")
          end
          hits = response["hits"]["hits"].as_a
          break if hits.empty?
          hits.each { |hit| yield hit }
          break unless id = scroll_id
          response = client.scroll({:scroll_id => id, :scroll => scroll}).as(JSON::Any)
        end
      ensure
        if id = scroll_id
          begin
            client.clear_scroll({:body => {"scroll_id" => [id]}})
          rescue ex
            Elasticsearch::Log.warn { "Failed to clear scroll: #{ex.class}" }
          end
        end
      end
    end

    # :nodoc:
    # The names in `index`. Without a name a search would run against every index.
    def self.index_names(index : String | Array(String)) : Array(String)
      names = (index.is_a?(Array) ? index : [index]).flat_map(&.split(',')).reject(&.empty?)
      raise ArgumentError.new("Required argument 'index' must name at least one index") if names.empty?
      names
    end
  end
end
