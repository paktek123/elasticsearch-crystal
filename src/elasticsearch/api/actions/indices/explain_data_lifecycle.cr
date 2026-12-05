module Elasticsearch
  module API
    module Indices
      module Actions
        # Get the data stream lifecycle status of the specified backing indices.
        #
        # @option arguments [List] :index Indices to explain (*Required*)
        # @option arguments [Boolean] :include_defaults Include default configuration in the response
        # @option arguments [Time] :master_timeout Timeout for connection to master node
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/data-streams-explain-lifecycle.html
        #
        def explain_data_lifecycle(arguments = {} of Symbol => String)
          if !arguments.has_key?(:index)
            raise ArgumentError.new("Required argument 'index' missing")
          end
          valid_params = [
            :include_defaults,
            :master_timeout,
          ]

          method = "GET"
          path = Utils.__pathify Utils.__escape(arguments[:index]), "_lifecycle", "explain"

          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
