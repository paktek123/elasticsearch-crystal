module Elasticsearch
  module API
    module Indices
      module Actions
        # Return true if the composable index template exists.
        def exists_index_template(arguments = {} of Symbol => String)
          Utils.__check_path_arguments(arguments, :name)
          arguments = arguments.dup

          if !arguments.has_key?(:name)
            raise ArgumentError.new("Required argument 'name' missing")
          end
          valid_params = [:local, :master_timeout, :flat_settings]

          method = "HEAD"
          path = Utils.__pathify "_index_template", Utils.__escape(arguments[:name].as(String))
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
