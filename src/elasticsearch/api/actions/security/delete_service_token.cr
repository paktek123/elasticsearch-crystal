module Elasticsearch
  module API
    module Security
      module Actions
        # Delete a service account token. *namespace*, *service* and *name* are required
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/security-api-delete-service-token.html
        #
        def delete_service_token(arguments = {} of Symbol => String)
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
          name = Utils.__path_segment(arguments[:name], "name")
          path = "_security/service/#{namespace}/#{service}/credential/token/#{name}"
          valid_params = [:refresh]
          params = Utils.__validate_and_extract_params arguments.reject(:namespace, :service, :name), valid_params

          perform_request("DELETE", path, params, nil).body
        end
      end
    end
  end
end
