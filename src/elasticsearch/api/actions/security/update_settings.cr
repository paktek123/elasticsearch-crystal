module Elasticsearch
  module API
    module Security
      module Actions
        # Update the user-configurable settings of the security indices. *body* is required,
        # keyed by `security`, `security-profile` and/or `security-tokens`
        #
        # @option arguments [String] :master_timeout Timeout for the connection to the master node
        # @option arguments [String] :timeout Timeout for the response
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/security-api-update-settings.html
        #
        def update_settings(arguments = {} of Symbol => String)
          if !arguments.has_key?(:body)
            raise ArgumentError.new("Required argument 'body' missing")
          end
          valid_params = [:master_timeout, :timeout]
          params = Utils.__validate_and_extract_params arguments, valid_params

          perform_request("PUT", "_security/settings", params, arguments[:body]?).body
        end
      end
    end
  end
end
