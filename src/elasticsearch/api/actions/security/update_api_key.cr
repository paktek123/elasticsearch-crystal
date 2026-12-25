module Elasticsearch
  module API
    module Security
      module Actions
        # Update an API key (optional body with role_descriptors, metadata). *id* is required
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/security-api-update-api-key.html
        #
        def update_api_key(arguments = {} of Symbol => String)
          if !arguments.has_key?(:id)
            raise ArgumentError.new("Required argument 'id' missing")
          end
          id = arguments[:id].to_s
          if id.strip.empty? || id == "." || id == ".."
            raise ArgumentError.new("Required argument 'id' must not be blank")
          end
          valid_params = [] of Symbol
          method = "PUT"
          path = Utils.__pathify "_security/api_key", URI.encode_www_form(id, space_to_plus: false)
          params = Utils.__validate_and_extract_params arguments.reject(:id), valid_params
          body = arguments[:body]?

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
