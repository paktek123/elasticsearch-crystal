module Elasticsearch
  module API
    module Snapshot
      module Actions
        # Check a repository for incorrect behaviour and measure its performance (ES 7.12+).
        # This writes and reads a substantial amount of data, and can run for a long time:
        # raise `:timeout` and `:request_timeout` for large analyses.
        #
        # @example
        #
        #     client.snapshot.repository_analyze repository: 'my-backups', blob_count: 10,
        #                                        max_blob_size: '1mb', timeout: '120s'
        #
        # @option arguments [String] :repository A repository name (*Required*)
        # @option arguments [Number] :blob_count Number of blobs to write (default: 100)
        # @option arguments [Boolean] :check_overwrite_protection Run the overwrite protection check (ES 9.5+)
        # @option arguments [Number] :concurrency Number of concurrent operations (default: 10)
        # @option arguments [Boolean] :detailed Return timing information for every operation
        # @option arguments [Number] :early_read_node_count Nodes performing an early read of each blob
        # @option arguments [String] :max_blob_size Maximum blob size (default: 10mb)
        # @option arguments [String] :max_total_data_size Limit on the total size of all blobs (default: 1gb)
        # @option arguments [Number] :rare_action_probability Probability of a rare action on each blob
        # @option arguments [Boolean] :rarely_abort_writes Rarely cancel writes before they complete
        # @option arguments [Number] :read_node_count Nodes reading each blob after writing
        # @option arguments [Number] :register_operation_count Minimum number of register operations
        # @option arguments [Number] :seed Seed for the pseudo-random number generator
        # @option arguments [Time] :timeout Time to wait for the analysis to complete (default: 30s)
        #
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/operation/operation-snapshot-repository-analyze
        #
        def repository_analyze(arguments = {} of Symbol => String)
          arguments = arguments.dup
          if !arguments.has_key?(:repository)
            raise ArgumentError.new("Required argument 'repository' missing")
          end
          valid_params = [
            :blob_count,
            :check_overwrite_protection,
            :concurrency,
            :detailed,
            :early_read_node_count,
            :max_blob_size,
            :max_total_data_size,
            :rare_action_probability,
            :rarely_abort_writes,
            :read_node_count,
            :register_operation_count,
            :seed,
            :timeout,
          ]

          repository = Utils.__path_segment(arguments.delete(:repository), "repository")

          method = "POST"
          path = Utils.__pathify("_snapshot", repository, "_analyze")
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil
          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
