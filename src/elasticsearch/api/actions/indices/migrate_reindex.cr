module Elasticsearch
  module API
    module Indices
      module Actions
        # Start a reindex task that migrates a data stream or index created in an older
        # version so that it can be used in a newer major version (8.18+ / 9.x).
        #
        # @example Migrate a data stream
        #
        #     client.indices.migrate_reindex({:body => {"source" => {"index" => "my-data-stream"}, "mode" => "upgrade"}})
        #
        # @option arguments [Hash] :body The migration configuration (`source.index` and `mode`; only data streams and `mode: upgrade` are supported) (*Required*)
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/data-stream-reindex.html
        #
        def migrate_reindex(arguments = {} of Symbol => String)
          if arguments[:body]?.nil?
            raise ArgumentError.new("Required argument 'body' missing")
          end

          method = "POST"
          path = "_migration/reindex"
          params = {} of String => String
          body = arguments[:body]

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
