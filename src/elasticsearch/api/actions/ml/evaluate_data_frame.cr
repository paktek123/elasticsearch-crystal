module Elasticsearch
  module API
    module ML
      module Actions
        # Evaluate the results of a data frame analysis against labelled data
        #
        # @option arguments [Hash] :body The `index`, `evaluation` and optional `query` (*Required*)
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/group/endpoint-ml-data-frame
        #
        def evaluate_data_frame(arguments = {} of Symbol => String)
          if !arguments.has_key?(:body)
            raise ArgumentError.new("Required argument 'body' missing")
          end
          valid_params = [] of Symbol
          method = "POST"
          path = Utils.__pathify "_ml/data_frame/_evaluate"
          body = arguments[:body]
          params = Utils.__validate_and_extract_params arguments.dup, valid_params

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
