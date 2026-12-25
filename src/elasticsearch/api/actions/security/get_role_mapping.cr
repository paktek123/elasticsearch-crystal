module Elasticsearch
  module API
    module Security
      module Actions
        # Get one, several (Array or comma-separated String) or, without *name*, all role mappings
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/security-api-get-role-mapping.html
        #
        def get_role_mapping(arguments = {} of Symbol => String)
          path = "_security/role_mapping"
          if arguments.has_key?(:name)
            name = arguments[:name]
            names = name.is_a?(Array) ? name.map(&.to_s) : name.to_s.split(',')
            if names.empty? || names.any?(&.blank?)
              raise ArgumentError.new("Argument 'name' must not be blank")
            end
            path += "/#{Utils.__encode_name_list(names)}"
          end
          valid_params = [] of Symbol
          params = Utils.__validate_and_extract_params arguments, valid_params

          perform_request("GET", path, params, nil).body
        end
      end
    end
  end
end
