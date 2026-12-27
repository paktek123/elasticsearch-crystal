module Elasticsearch
  module API
    module Security
      module Actions
        # Create or update application privileges. *body* is required: application names
        # mapping privilege names to their `actions` (and optional `metadata`)
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/security-api-put-privileges.html
        #
        def put_privileges(arguments = {} of Symbol => String)
          if !arguments.has_key?(:body)
            raise ArgumentError.new("Required argument 'body' missing")
          end
          valid_params = [:refresh]
          params = Utils.__validate_and_extract_params arguments, valid_params

          perform_request("PUT", "_security/privilege", params, arguments[:body]?).body
        end
      end
    end
  end
end
