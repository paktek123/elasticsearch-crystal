module Elasticsearch
  module API
    module Indices
      module Actions
        # Delete a composable index template.
        def delete_index_template(arguments = {} of Symbol => String)
          Utils.__check_path_arguments(arguments, :name)
          arguments = arguments.dup

          if !arguments.has_key?(:name)
            raise ArgumentError.new("Required argument 'name' missing")
          end
          valid_params = [:master_timeout, :timeout]

          method = "DELETE"
          path = Utils.__pathify "_index_template", Utils.__escape(arguments[:name].as(String))
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
