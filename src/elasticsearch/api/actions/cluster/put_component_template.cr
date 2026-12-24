module Elasticsearch
  module API
    module Cluster
      module Actions
        # Create or update a component template (ES 7.8+), used by index templates through composed_of.
        def put_component_template(arguments = {} of Symbol => String)
          if !arguments.has_key?(:name) || !arguments.has_key?(:body)
            raise ArgumentError.new("Required argument 'name' or 'body' missing")
          end
          valid_params = [:create, :master_timeout, :cause]

          method = "PUT"
          path = Utils.__pathify "_component_template", Utils.__path_segment(arguments[:name], "name")
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = arguments[:body]

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
