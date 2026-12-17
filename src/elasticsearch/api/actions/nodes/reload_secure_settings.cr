module Elasticsearch
  module API
    module Nodes
      module Actions
        # Reloads the secure settings (keystore) on the selected nodes.
        #
        # @example
        #
        #     client.nodes.reload_secure_settings
        #
        # @option arguments [List] :node_id Comma-separated list of node IDs or names to span the reload/reinit call;
        #                                   leave empty for all nodes
        # @option arguments [Time] :timeout Explicit operation timeout
        # @option arguments [Hash] :body Optional, e.g. `{"secure_settings_password": "..."}`.
        #                                Note: the client currently speaks plain HTTP only, so the
        #                                password is not encrypted in transit; use a trusted network
        #                                or a TLS-terminating proxy until HTTPS is supported.
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/secure-settings.html#reloadable-secure-settings
        #
        def reload_secure_settings(arguments = {} of Symbol => String)
          valid_params = [:timeout]

          node_id = arguments.delete(:node_id) || ""
          if node_id.to_s.matches?(%r{[/?#\\]|\.\.})
            raise ArgumentError.new("Invalid 'node_id'")
          end

          method = "POST"
          path = Utils.__pathify "_nodes", Utils.__listify(node_id.to_s), "reload_secure_settings"
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = arguments[:body]?

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
