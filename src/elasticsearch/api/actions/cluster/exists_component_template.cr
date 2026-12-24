module Elasticsearch
  module API
    module Cluster
      module Actions
        # Return true if the component template exists.
        def exists_component_template(arguments = {} of Symbol => String)
          if !arguments.has_key?(:name)
            raise ArgumentError.new("Required argument 'name' missing")
          end
          valid_params = [:local, :master_timeout]

          method = "HEAD"
          path = Utils.__pathify "_component_template", Utils.__path_segment(arguments[:name], "name")
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          begin
            perform_request(method, path, params, body).status == 200
          rescue Elasticsearch::NotFoundError
            false
          end
        end
      end
    end
  end
end
