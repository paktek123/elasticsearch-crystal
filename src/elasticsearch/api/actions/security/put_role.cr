module Elasticsearch
  module API
    module Security
      module Actions
        # Create or update a role. *name* and *body* are required
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/security-api-put-role.html
        #
        def put_role(arguments = {} of Symbol => String)
          if arguments[:name]?.to_s.blank?
            raise ArgumentError.new("Required argument 'name' missing")
          end
          if !arguments.has_key?(:body)
            raise ArgumentError.new("Required argument 'body' missing")
          end
          valid_params = [:refresh]
          params = Utils.__validate_and_extract_params arguments, valid_params

          perform_request("PUT", "_security/role/#{Utils.__encode_segment(arguments[:name])}", params, arguments[:body]?).body
        end
      end
    end
  end
end
