module Elasticsearch
  module API
    module Snapshot
      module Actions
        # Return information about specific (or all) snapshots
        #
        # @example Return information about the `snapshot-2` snapshot
        #
        #     client.snapshot.get repository: 'my-backup', snapshot: 'snapshot-2'
        #
        # @example Return information about multiple snapshots
        #
        #     client.snapshot.get repository: 'my-backup', snapshot: ['snapshot-2', 'snapshot-3']
        #
        # @example Return information about all snapshots in the repository
        #
        #     client.snapshot.get repository: 'my-backup', snapshot: '_all'
        #
        # @option arguments [String] :repository A repository name (*Required*)
        # @option arguments [List] :snapshot A comma-separated list of snapshot names (*Required*)
        # @option arguments [Boolean] :ignore_unavailable Whether to ignore unavailable snapshots, defaults to #                                                 false which means a SnapshotMissingException is thrown
        # @option arguments [Time] :master_timeout Explicit operation timeout for connection to master node
        # @option arguments [String] :after Pagination token from the `next` field of the previous response
        # @option arguments [String] :from_sort_value Value of the sort column to start from
        # @option arguments [Boolean] :include_repository Include the repository name in each snapshot
        # @option arguments [Boolean] :index_details Include details of each index in the snapshot
        # @option arguments [Boolean] :index_names Include the index names in each snapshot (ES 8.3+)
        # @option arguments [Number] :offset Numeric offset to start from (not with `:after`)
        # @option arguments [String] :order Sort order, `asc` or `desc`
        # @option arguments [Number] :size Maximum number of snapshots to return
        # @option arguments [String] :slm_policy_filter Comma-separated SLM policy name patterns
        # @option arguments [String] :sort Column to sort by (default: `start_time`)
        # @option arguments [String] :state Comma-separated snapshot states to return (ES 9.1+)
        # @option arguments [Boolean] :verbose Include additional information; `false` does not support
        #                                      sorting, pagination or SLM policy filtering
        # @option arguments [Number,List] :ignore The list of HTTP errors to ignore
        #
        # @see http://www.elasticsearch.org/guide/en/elasticsearch/reference/master/modules-snapshots.html
        #
        def get(arguments = {} of Symbol => String)
          Utils.__check_path_arguments(arguments, :repository, :snapshot)
          arguments = arguments.dup

          if !arguments.has_key?(:repository) || !arguments.has_key?(:snapshot)
            raise ArgumentError.new("Required argument 'snapshot' or 'repository' missing")
          end

          valid_params = [
            :after,
            :from_sort_value,
            :ignore_unavailable,
            :include_repository,
            :index_details,
            :index_names,
            :master_timeout,
            :offset,
            :order,
            :size,
            :slm_policy_filter,
            :sort,
            :state,
            :verbose,
          ]

          repository = arguments.delete(:repository)
          snapshot = arguments.delete(:snapshot)

          method = "GET"
          path = Utils.__pathify("_snapshot", Utils.__escape(repository.as(String)), Utils.__listify(Utils.__list_names(snapshot, "snapshot", required: true)))
          arguments = Utils.__sort_booleans(arguments)
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
