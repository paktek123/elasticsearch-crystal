module Elasticsearch
  module API
    module SearchApplication
      module Actions
        # Create or update a search application (Elasticsearch 8.8+, beta)
        #
        # @option arguments [String] :name Search application name (*Required*)
        # @option arguments [Hash] :body `indices` and an optional `template` (*Required*)
        # @option arguments [Boolean] :create Fail if the search application already exists (default: false)
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/put-search-application.html
        #
        def put(arguments = {} of Symbol => String)
          if !arguments.has_key?(:name)
            raise ArgumentError.new("Required argument 'name' missing")
          end
          if !arguments.has_key?(:body)
            raise ArgumentError.new("Required argument 'body' missing")
          end
          valid_params = [
            :create,
          ]
          method = "PUT"
          path = Utils.__pathify "_application/search_application", Utils.__path_segment(arguments[:name], "name")
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = arguments[:body]

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
