module Elasticsearch
  module API
    module Logstash
      module Actions
        # Return Logstash pipelines used by centralized pipeline management
        #
        # @option arguments [String, Array] :id Comma separated list of pipeline ids; omit to return all pipelines
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/logstash-api-get-pipeline.html
        #
        def get_pipeline(arguments = {} of Symbol => String)
          id = arguments[:id]?
          id = Utils.__required_path_list(id, "id") unless id.nil?
          valid_params = [] of Symbol
          method = "GET"
          path = Utils.__pathify "_logstash/pipeline", id.to_s
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
