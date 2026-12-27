module Elasticsearch
  module API
    module Snapshot
      module Actions
        # Verify the integrity of the contents of a repository.
        #
        # Elasticsearch 9.x only, experimental (technical preview): parameters and the response
        # format may change. Stop writing to the repository while it runs.
        #
        # @example
        #
        #     client.snapshot.repository_verify_integrity repository: 'my-backups'
        #
        # @option arguments [String,Array] :repository A repository name (*Required*)
        # @option arguments [Number] :blob_thread_pool_concurrency Blobs to verify at once
        # @option arguments [Number] :index_snapshot_verification_concurrency Index snapshots to verify at once per index
        # @option arguments [Number] :index_verification_concurrency Indices to verify at once
        # @option arguments [String] :max_bytes_per_sec Read rate limit when verifying blob contents
        # @option arguments [Number] :max_failed_shard_snapshots Shard snapshot failures to track before failing
        # @option arguments [Number] :meta_thread_pool_concurrency Concurrent snapshot metadata operations
        # @option arguments [Number] :snapshot_verification_concurrency Snapshots to verify at once
        # @option arguments [Boolean] :verify_blob_contents Verify the checksum of every data blob (slow)
        #
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/operation/operation-snapshot-repository-verify-integrity
        #
        def repository_verify_integrity(arguments = {} of Symbol => String)
          arguments = arguments.dup
          if !arguments.has_key?(:repository)
            raise ArgumentError.new("Required argument 'repository' missing")
          end
          valid_params = [
            :blob_thread_pool_concurrency,
            :index_snapshot_verification_concurrency,
            :index_verification_concurrency,
            :max_bytes_per_sec,
            :max_failed_shard_snapshots,
            :meta_thread_pool_concurrency,
            :snapshot_verification_concurrency,
            :verify_blob_contents,
          ]

          repository = Utils.__required_path_list(arguments.delete(:repository), "repository")

          method = "POST"
          path = Utils.__pathify("_snapshot", repository, "_verify_integrity")
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil
          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
