module Elasticsearch
  module API
    module ILM
      module Actions
        # Manually move an index to a specific lifecycle step
        #
        # @option arguments [String] :index The index name (*Required*)
        # @option arguments [Hash] :body The current and next step (*Required*)
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/ilm-move-to-step.html
        #
        def move_to_step(arguments = {} of Symbol => String)
          if !arguments.has_key?(:index) || !arguments.has_key?(:body)
            raise ArgumentError.new("Required argument 'index' or 'body' missing")
          end
          valid_params = [] of Symbol

          index = arguments.delete(:index)
          body = arguments.delete(:body)

          method = "POST"
          path = Utils.__pathify("_ilm", "move", Utils.__escape(index.as(String)))
          params = Utils.__validate_and_extract_params arguments, valid_params

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
