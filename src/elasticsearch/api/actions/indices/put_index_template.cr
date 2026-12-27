module Elasticsearch
  module API
    module Indices
      module Actions
        # Create or update a composable index template (ES 7.8+). Replaces the deprecated put_template.
        def put_index_template(arguments = {} of Symbol => String)
          Utils.__check_path_arguments(arguments, :name)
          arguments = arguments.dup

          if !arguments.has_key?(:name) || !arguments.has_key?(:body)
            raise ArgumentError.new("Required argument 'name' or 'body' missing")
          end
          valid_params = [:create, :master_timeout, :cause]

          method = "PUT"
          path = Utils.__pathify "_index_template", Utils.__escape(arguments[:name].as(String))
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = arguments[:body]

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
