module Elasticsearch
  module API
    module Cat
      module Actions
        # Shows the snapshots of one repository, or of all repositories
        #
        # @example Return snapshots for 'my_repository'
        #
        #     client.cat.snapshots repository: 'my_repository'
        #
        # @example Return id, status and start_epoch for 'my_repository'
        #
        #     client.cat.snapshots repository: 'my_repository', h: 'id,status,start_epoch'
        #
        # @option arguments [String] :repository Snapshot repository (optional)
        # @option arguments [Time] :master_timeout Explicit operation timeout for connection to master node
        # @option arguments [List] :h Comma-separated list of column names to display
        # @option arguments [Boolean] :help Return help information
        # @option arguments [Boolean] :v Verbose mode. Display column headers
        # @option arguments [List] :s Comma-separated list of column names or column aliases to sort by
        # @option arguments [String] :bytes The unit used to display byte values (e.g. b, kb, mb, gb)
        # @option arguments [Boolean] :ignore_unavailable Ignore missing, closed or otherwise unavailable concrete targets (default: false)
        # @option arguments [String] :time The unit used to display time values (e.g. ms, s, m, h)
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/cat-snapshots.html
        #
        def snapshots(arguments = {} of Symbol => String)
          valid_params = [
            :master_timeout,
            :h,
            :help,
            :v,
            :s,
            :bytes,
            :ignore_unavailable,
            :time,
          ]

          arguments = arguments.dup
          repository = arguments.delete(:repository) || ""

          method = "GET"
          arguments = Utils.__sort_booleans(arguments)
          path = Utils.__pathify "_cat/snapshots", Utils.__escape(repository.as(String))
          params = Utils.__validate_and_extract_params arguments, valid_params
          params[:h] = Utils.__listify(Utils.__list_names(params[:h], "h")) if params.has_key?(:h)
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
