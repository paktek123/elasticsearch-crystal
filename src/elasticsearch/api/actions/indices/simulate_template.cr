module Elasticsearch
  module API
    module Indices
      module Actions
        # Simulate the result of applying an existing (by name) or inline (body) index template.
        def simulate_template(arguments = {} of Symbol => String)
          valid_params = [:create, :cause, :master_timeout, :include_defaults]

          method = "POST"
          path = Utils.__pathify "_index_template/_simulate", Utils.__escape(arguments[:name]?.try(&.as(String)) || "")
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = arguments.has_key?(:body) ? arguments[:body] : nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
