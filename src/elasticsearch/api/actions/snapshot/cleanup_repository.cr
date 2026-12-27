module Elasticsearch
  module API
    module Snapshot
      module Actions
        # Remove stale data, not referenced by any snapshot, from a repository (ES 7.4+)
        #
        # @example
        #
        #     client.snapshot.cleanup_repository repository: 'my-backups'
        #
        # @option arguments [String] :repository A repository name (*Required*)
        # @option arguments [Time] :master_timeout Explicit operation timeout for connection to master node
        # @option arguments [Time] :timeout Explicit operation timeout
        #
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/operation/operation-snapshot-cleanup-repository
        #
        def cleanup_repository(arguments = {} of Symbol => String)
          arguments = arguments.dup
          if !arguments.has_key?(:repository)
            raise ArgumentError.new("Required argument 'repository' missing")
          end
          valid_params = [
            :master_timeout,
            :timeout,
          ]

          repository = Utils.__path_segment(arguments.delete(:repository), "repository")

          method = "POST"
          path = Utils.__pathify("_snapshot", repository, "_cleanup")
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil
          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
