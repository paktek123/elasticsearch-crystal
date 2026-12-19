module Elasticsearch
  module API
    module Indices
      module Actions
        # Cancel a running migrate-reindex task for a data stream or index (8.18+ / 9.x).
        #
        # @example Cancel the migration
        #
        #     client.indices.cancel_migrate_reindex({:index => "my-data-stream"})
        #
        # @option arguments [String] :index The data stream or index name being migrated (*Required*)
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/data-stream-reindex.html
        #
        def cancel_migrate_reindex(arguments = {} of Symbol => String)
          if arguments[:index]?.nil?
            raise ArgumentError.new("Required argument 'index' missing")
          end

          method = "POST"
          path = Utils.__pathify "_migration/reindex", Utils.__path_segment(arguments[:index], "index"), "_cancel"
          params = {} of String => String
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
