module Elasticsearch
  module API
    module Snapshot
      module Actions
        # Clone all or part of a snapshot into another snapshot in the same repository (ES 7.10+)
        #
        # @example
        #
        #     client.snapshot.clone repository: 'my-backups', snapshot: 'snapshot-1',
        #                           target_snapshot: 'snapshot-1-copy', body: { indices: 'foo,bar' }
        #
        # @option arguments [String] :repository A repository name (*Required*)
        # @option arguments [String] :snapshot The source snapshot name (*Required*)
        # @option arguments [String] :target_snapshot The target snapshot name (*Required*)
        # @option arguments [Hash] :body The indices to clone, as `indices` (*Required*)
        # @option arguments [Time] :master_timeout Explicit operation timeout for connection to master node
        #
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/operation/operation-snapshot-clone
        #
        def clone(arguments = {} of Symbol => String)
          arguments = arguments.dup
          [:repository, :snapshot, :target_snapshot, :body].each do |key|
            raise ArgumentError.new("Required argument '#{key}' missing") unless arguments.has_key?(key)
          end
          valid_params = [
            :master_timeout,
          ]

          repository = Utils.__path_segment(arguments.delete(:repository), "repository")
          snapshot = Utils.__path_segment(arguments.delete(:snapshot), "snapshot")
          target = Utils.__path_segment(arguments.delete(:target_snapshot), "target_snapshot")

          method = "PUT"
          path = Utils.__pathify("_snapshot", repository, snapshot, "_clone", target)
          body = arguments[:body]
          params = Utils.__validate_and_extract_params arguments, valid_params
          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
