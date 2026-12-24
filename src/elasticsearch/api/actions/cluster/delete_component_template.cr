module Elasticsearch
  module API
    module Cluster
      module Actions
        # Delete a component template.
        def delete_component_template(arguments = {} of Symbol => String)
          if !arguments.has_key?(:name)
            raise ArgumentError.new("Required argument 'name' missing")
          end
          valid_params = [:master_timeout, :timeout]

          method = "DELETE"
          path = Utils.__pathify "_component_template", Utils.__path_segment(arguments[:name], "name")
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
