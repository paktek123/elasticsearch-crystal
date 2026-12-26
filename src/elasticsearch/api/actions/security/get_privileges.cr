module Elasticsearch
  module API
    module Security
      module Actions
        # Get all application privileges, those of *application*, or those named *name* within it
        # (both a String, comma-separated String or Array). *name* requires *application*.
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/security-api-get-privileges.html
        #
        def get_privileges(arguments = {} of Symbol => String)
          path = "_security/privilege"
          if arguments.has_key?(:application)
            path += "/#{Utils.__required_name_list(arguments[:application], "application")}"
            if arguments.has_key?(:name)
              path += "/#{Utils.__required_name_list(arguments[:name], "name")}"
            end
          elsif arguments.has_key?(:name)
            raise ArgumentError.new("Argument 'name' requires 'application'")
          end
          valid_params = [] of Symbol
          params = Utils.__validate_and_extract_params arguments.reject(:application, :name), valid_params

          perform_request("GET", path, params, nil).body
        end
      end
    end
  end
end
