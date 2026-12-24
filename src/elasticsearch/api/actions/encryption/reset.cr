module Elasticsearch
  module API
    module Encryption
      module Actions
        # Reset the project encryption key.
        #
        # EXPERIMENTAL, Elasticsearch 9.5+, and DESTRUCTIVE: it destroys the current project
        # encryption key and generates a new one. All data encrypted under the old key becomes
        # permanently unrecoverable.
        #
        # @option arguments [Boolean] :accept_data_loss Must be exactly `true` (required)
        # @option arguments [Time] :master_timeout Period to wait for a connection to the master node
        # @option arguments [Time] :timeout Period to wait for a response
        #
        # @raise [ArgumentError] unless `:accept_data_loss` is `true`; no request is sent
        #
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/operation/operation-encryption-reset
        #
        def reset(arguments = {} of Symbol => String)
          unless arguments[:accept_data_loss]? == true
            raise ArgumentError.new("Argument 'accept_data_loss' must be true: resetting the encryption key permanently destroys encrypted data")
          end

          valid_params = [:accept_data_loss, :master_timeout, :timeout]
          method = "POST"
          path = "_encryption/_reset"
          params = Utils.__validate_and_extract_params arguments.clone, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
