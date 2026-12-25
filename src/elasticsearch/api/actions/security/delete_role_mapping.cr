module Elasticsearch
  module API
    module Security
      module Actions
        # Delete a role mapping. *name* is required
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/security-api-delete-role-mapping.html
        #
        def delete_role_mapping(arguments = {} of Symbol => String)
          if arguments[:name]?.to_s.blank?
            raise ArgumentError.new("Required argument 'name' missing")
          end
          valid_params = [:refresh]
          params = Utils.__validate_and_extract_params arguments, valid_params

          perform_request("DELETE", "_security/role_mapping/#{Utils.__encode_segment(arguments[:name])}", params, nil).body
        end
      end
    end
  end
end
