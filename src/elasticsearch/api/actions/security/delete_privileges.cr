module Elasticsearch
  module API
    module Security
      module Actions
        # Delete application privileges. *application* (one application name, not a list) and
        # *name* (a String, comma-separated String or Array) are required
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/security-api-delete-privilege.html
        #
        def delete_privileges(arguments = {} of Symbol => String)
          application = Utils.__required_application(arguments[:application]?)
          name = Utils.__required_name_list(arguments[:name]?, "name")
          valid_params = [:refresh]
          params = Utils.__validate_and_extract_params arguments.reject(:application, :name), valid_params

          perform_request("DELETE", "_security/privilege/#{application}/#{name}", params, nil).body
        end
      end
    end
  end
end
