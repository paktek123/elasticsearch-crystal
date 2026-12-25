module Elasticsearch
  module API
    module Security
      module Actions
        # Get one, several (Array or comma-separated String) or, without *name*, all roles
        # `include_implicit` needs Elasticsearch 9.5+
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/security-api-get-role.html
        #
        def get_role(arguments = {} of Symbol => String)
          path = "_security/role"
          if arguments.has_key?(:name)
            name = arguments[:name]
            names = name.is_a?(Array) ? name.map(&.to_s) : name.to_s.split(',')
            if names.empty? || names.any?(&.blank?)
              raise ArgumentError.new("Argument 'name' must not be blank")
            end
            path += "/#{Utils.__encode_name_list(names)}"
          end
          valid_params = [:include_implicit]
          params = Utils.__validate_and_extract_params arguments, valid_params

          perform_request("GET", path, params, nil).body
        end
      end
    end
  end
end
