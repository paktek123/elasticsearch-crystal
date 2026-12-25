module Elasticsearch
  module API
    module Security
      module Actions
        # List the token credentials of a service account (Elasticsearch 7.13+).
        # *namespace* and *service* are required
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/security-api-get-service-credentials.html
        #
        def get_service_credentials(arguments = {} of Symbol => String)
          if !arguments.has_key?(:namespace)
            raise ArgumentError.new("Required argument 'namespace' missing")
          end
          if !arguments.has_key?(:service)
            raise ArgumentError.new("Required argument 'service' missing")
          end
          namespace = Utils.__path_segment(arguments[:namespace], "namespace")
          service = Utils.__path_segment(arguments[:service], "service")
          path = "_security/service/#{namespace}/#{service}/credential"
          valid_params = [] of Symbol
          params = Utils.__validate_and_extract_params arguments.reject(:namespace, :service), valid_params

          perform_request("GET", path, params, nil).body
        end
      end
    end
  end
end
