module Elasticsearch
  module API
    module Security
      module Actions
        # Create or update several roles. The :body is {"roles" => {name => role}}.
        # Elasticsearch 8.15+. A role that fails is reported under "errors" in the response
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/security-api-bulk-put-role.html
        #
        def bulk_put_role(arguments = {} of Symbol => String)
          if !arguments[:body]?
            raise ArgumentError.new("Required argument 'body' missing")
          end
          valid_params = [:refresh]
          params = Utils.__validate_and_extract_params arguments, valid_params

          perform_request("POST", "_security/role", params, arguments[:body]?).body
        end
      end
    end
  end
end
