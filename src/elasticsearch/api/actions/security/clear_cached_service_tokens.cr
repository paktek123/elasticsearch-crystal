module Elasticsearch
  module API
    module Security
      module Actions
        # Evict service account tokens from the caches. *namespace*, *service* and
        # *name* (a name, an Array or comma-separated String of names, or `*`) are required
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/security-api-clear-service-token-caches.html
        #
        def clear_cached_service_tokens(arguments = {} of Symbol => String)
          if !arguments.has_key?(:namespace)
            raise ArgumentError.new("Required argument 'namespace' missing")
          end
          if !arguments.has_key?(:service)
            raise ArgumentError.new("Required argument 'service' missing")
          end
          if !arguments.has_key?(:name)
            raise ArgumentError.new("Required argument 'name' missing")
          end
          namespace = Utils.__path_segment(arguments[:namespace], "namespace")
          service = Utils.__path_segment(arguments[:service], "service")
          name = arguments[:name]
          names = name.is_a?(Array) ? name.map(&.to_s) : name.to_s.split(',')
          if names.empty? || names.any?(&.blank?)
            raise ArgumentError.new("Argument 'name' must not be blank")
          end
          path = "_security/service/#{namespace}/#{service}/credential/token/#{Utils.__encode_name_list(names)}/_clear_cache"
          valid_params = [] of Symbol
          params = Utils.__validate_and_extract_params arguments.reject(:namespace, :service, :name), valid_params

          perform_request("POST", path, params, nil).body
        end
      end
    end
  end
end
