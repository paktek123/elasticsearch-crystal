module Elasticsearch
  module API
    module SearchableSnapshots
      module Actions
        # Mount an index from a snapshot as a searchable snapshot index.
        #
        # @example
        #
        #     client.searchable_snapshots.mount({:repository => "backups", :snapshot => "snap1",
        #                                        :storage => "full_copy", :body => {"index" => "logs"}})
        #
        # @option arguments [String] :repository A repository name (*Required*)
        # @option arguments [String] :snapshot A snapshot name (*Required*)
        # @option arguments [Hash] :body The index to mount (`index`) and optional `renamed_index`,
        #                                `index_settings` and `ignore_index_settings` (*Required*)
        # @option arguments [String] :storage Mount option: full_copy (default) or shared_cache
        # @option arguments [Boolean] :wait_for_completion Block until the operation has completed
        # @option arguments [Time] :master_timeout Explicit operation timeout for connection to master node
        #
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/operation/operation-searchable-snapshots-mount
        #
        def mount(arguments = {} of Symbol => String)
          arguments = arguments.dup
          raise ArgumentError.new("Required argument 'body' missing") unless arguments.has_key?(:body)
          valid_params = [
            :master_timeout,
            :storage,
            :wait_for_completion,
          ]

          repository = Utils.__path_segment(arguments.delete(:repository), "repository")
          snapshot = Utils.__path_segment(arguments.delete(:snapshot), "snapshot")

          method = "POST"
          path = Utils.__pathify "_snapshot", repository, snapshot, "_mount"
          body = arguments[:body]
          params = Utils.__validate_and_extract_params arguments, valid_params

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
