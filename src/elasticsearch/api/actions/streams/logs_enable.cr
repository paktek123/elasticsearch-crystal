module Elasticsearch
  module API
    module Streams
      module Actions
        # Enable a logs stream for the cluster. Experimental, Elasticsearch 9.1+.
        # 9.1.x releases only serve it with the `logs_stream` feature flag.
        #
        # Elasticsearch rejects this with a 409 if an index or data stream called `<name>`, or
        # starting with `<name>.`, already exists.
        #
        # @option arguments [String] :name The stream to enable: `logs.otel` or `logs.ecs` (9.4+), or
        #   `logs` (the only one on 9.1 to 9.3, deprecated in 9.4). Wildcards, lists and `_all` raise
        #   ArgumentError (*Required*)
        # @option arguments [Time] :master_timeout Period to wait for a connection to the master node
        # @option arguments [Time] :timeout Period to wait for a response
        #
        # @see https://www.elastic.co/docs/api/elasticsearch/operation/operation-streams-logs-enable
        #
        def logs_enable(arguments = {} of Symbol => String)
          if !arguments.has_key?(:name)
            raise ArgumentError.new("Required argument 'name' missing")
          end
          valid_params = [:master_timeout, :timeout]

          arguments = arguments.dup
          name = arguments.delete(:name)

          # __single_name does not reject whitespace-only names.
          if name.to_s.blank?
            raise ArgumentError.new("Invalid value for 'name'")
          end

          method = "POST"
          path = Utils.__pathify("_streams", Utils.__single_name(name, "name"), "_enable")
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
