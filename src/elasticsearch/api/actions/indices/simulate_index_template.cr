module Elasticsearch
  module API
    module Indices
      module Actions
        # Simulate the template that would apply to an index name; optional body is an index template to apply.
        def simulate_index_template(arguments = {} of Symbol => String)
          Utils.__check_path_arguments(arguments, :name)
          arguments = arguments.dup

          if !arguments.has_key?(:name)
            raise ArgumentError.new("Required argument 'name' missing")
          end
          valid_params = [:create, :cause, :master_timeout, :include_defaults]

          method = "POST"
          path = Utils.__pathify "_index_template/_simulate_index", Utils.__escape(arguments[:name].as(String))
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = arguments.has_key?(:body) ? arguments[:body] : nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
