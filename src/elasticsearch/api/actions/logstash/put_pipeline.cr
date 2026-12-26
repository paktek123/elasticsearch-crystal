module Elasticsearch
  module API
    module Logstash
      module Actions
        # Create or replace a Logstash pipeline used by centralized pipeline management
        #
        # @option arguments [String] :id Pipeline ID (*Required*)
        # @option arguments [Hash] :body The pipeline definition (*Required*)
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/logstash-api-put-pipeline.html
        #
        def put_pipeline(arguments = {} of Symbol => String)
          if !arguments.has_key?(:id)
            raise ArgumentError.new("Required argument 'id' missing")
          end
          if !arguments.has_key?(:body)
            raise ArgumentError.new("Required argument 'body' missing")
          end
          valid_params = [] of Symbol
          method = "PUT"
          path = Utils.__pathify "_logstash/pipeline", Utils.__path_segment(arguments[:id], "id")
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = arguments[:body]

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
