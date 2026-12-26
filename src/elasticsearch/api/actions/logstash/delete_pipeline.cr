module Elasticsearch
  module API
    module Logstash
      module Actions
        # Delete a Logstash pipeline used by centralized pipeline management
        #
        # @option arguments [String] :id Pipeline ID (*Required*)
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/logstash-api-delete-pipeline.html
        #
        def delete_pipeline(arguments = {} of Symbol => String)
          if !arguments.has_key?(:id)
            raise ArgumentError.new("Required argument 'id' missing")
          end
          valid_params = [] of Symbol
          method = "DELETE"
          path = Utils.__pathify "_logstash/pipeline", Utils.__path_segment(arguments[:id], "id")
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
