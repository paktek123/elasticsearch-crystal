module Elasticsearch
  module API
    module Fleet
      module Actions
        # Get the current global checkpoints of an index (Elasticsearch 7.13+).
        # Designed for use by Fleet Server.
        #
        # @example
        #
        #     client.fleet.global_checkpoints({:index => "my-index"})
        #
        # @option arguments [String] :index A single index, or an alias of a single index (*Required*)
        # @option arguments [Boolean] :wait_for_advance Wait for the global checkpoints to advance past `checkpoints`
        # @option arguments [Boolean] :wait_for_index Wait for the index to exist (needs `wait_for_advance`)
        # @option arguments [String|Array] :checkpoints The previous global checkpoints, one per shard
        # @option arguments [String] :timeout How long to wait for the checkpoints to advance
        #
        def global_checkpoints(arguments = {} of Symbol => String)
          arguments = arguments.dup
          index = Utils.__single_name(arguments.delete(:index), "index")

          valid_params = [:wait_for_advance, :wait_for_index, :checkpoints, :timeout]
          params = {} of Symbol => String
          Utils.__validate_and_extract_params(arguments, valid_params).each do |k, v|
            params[k] = v.is_a?(Array) ? v.join(",") : v.to_s
          end

          perform_request("GET", Utils.__pathify(index, "_fleet", "global_checkpoints"), params, nil).body
        end
      end
    end
  end
end
