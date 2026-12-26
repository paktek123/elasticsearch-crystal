module Elasticsearch
  module API
    module Security
      module Actions
        # Get the SAML metadata (XML) of the Service Provider of realm :realm_name (required)
        #
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/operation/operation-security-saml-service-provider-metadata
        #
        def saml_service_provider_metadata(arguments = {} of Symbol => String)
          if !arguments.has_key?(:realm_name)
            raise ArgumentError.new("Required argument 'realm_name' missing")
          end
          realm_name = Utils.__path_segment(arguments[:realm_name], "realm_name")
          valid_params = [] of Symbol
          params = Utils.__validate_and_extract_params arguments.reject(:realm_name), valid_params

          perform_request("GET", "_security/saml/metadata/#{realm_name}", params, nil).body
        end
      end
    end
  end
end
