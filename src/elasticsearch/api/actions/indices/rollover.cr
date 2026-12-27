module Elasticsearch
  module API
    module Indices
      module Actions
        # The rollover index API rolls an alias over to a new index when the existing index
        # is considered to be too large or too old
        #
        # @option arguments [String] :alias The name of the alias to rollover (*Required*)
        # @option arguments [String] :new_index The name of the rollover index
        # @option arguments [Hash] :body The conditions that needs to be met for executing rollover (optional)
        # @option arguments [Number] :wait_for_active_shards Wait until the specified number of shards is active
        # @option arguments [Time] :timeout Explicit operation timeout
        # @option arguments [Time] :master_timeout Specify timeout for connection to master
        # @option arguments [Boolean] :dry_run Check the conditions without rolling over
        # @option arguments [Boolean] :lazy Roll the data stream over at the next write (data streams only)
        #
        # @see http://www.elastic.co/guide/en/elasticsearch/reference/master/indices-rollover-index.html
        #
        def rollover(arguments = {} of Symbol => String)
          Utils.__check_path_arguments(arguments, :alias)
          if !arguments.has_key?(:alias)
            raise ArgumentError.new("Required argument 'alias' missing")
          end

          valid_params = [
            :wait_for_active_shards,
            :timeout,
            :master_timeout,
            :dry_run,
            :lazy,
          ]

          arguments = arguments.clone

          source = arguments.delete(:alias)
          target = arguments.delete(:new_index)

          method = "POST"
          path = Utils.__pathify Utils.__path_segment(source, "alias"), "_rollover", target ? Utils.__path_segment(target, "new_index") : ""
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = arguments[:body]?

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
