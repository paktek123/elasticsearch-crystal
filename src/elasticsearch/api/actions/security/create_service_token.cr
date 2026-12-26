module Elasticsearch
  module API
    module Security
      module Actions
        # Create a service account token; without *name* one is generated.
        # *namespace* and *service* are required. The token never expires and is only
        # returned here: do not log it
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/security-api-create-service-token.html
        #
        def create_service_token(arguments = {} of Symbol => String)
          if !arguments.has_key?(:namespace)
            raise ArgumentError.new("Required argument 'namespace' missing")
          end
          if !arguments.has_key?(:service)
            raise ArgumentError.new("Required argument 'service' missing")
          end
          namespace = Utils.__path_segment(arguments[:namespace], "namespace")
          service = Utils.__path_segment(arguments[:service], "service")
          path = "_security/service/#{namespace}/#{service}/credential/token"
          method = "POST"
          if arguments.has_key?(:name)
            path += "/#{Utils.__path_segment(arguments[:name], "name")}"
            method = "PUT"
          end
          valid_params = [:refresh]
          params = Utils.__validate_and_extract_params arguments.reject(:namespace, :service, :name), valid_params

          # A second send of a named token fails as a conflict, so never retried once sent
          perform_request(method, path, params, nil, retry: false).body
        end
      end
    end
  end
end
