module Elasticsearch
  module API
    module Ingest
      module Actions
        # Add or update a specified pipeline
        #
        # @option arguments [String] :id Pipeline ID (*Required*)
        # @option arguments [Hash] :body The ingest definition (*Required*)
        # @option arguments [Time] :master_timeout Explicit operation timeout for connection to master node
        # @option arguments [Time] :timeout Explicit operation timeout
        # @option arguments [Number] :if_version Only update the pipeline if it has this version
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/plugins/master/ingest.html
        #
        def put_pipeline(arguments = {} of Symbol => String)
          Utils.__check_path_arguments(arguments, :id)
          if !arguments.has_key?(:id) || !arguments.has_key?(:body)
            raise ArgumentError.new("Required argument 'body' missing")
          end
          valid_params = [
            :master_timeout,
            :timeout,
            :if_version,
          ]
          method = "PUT"
          path = Utils.__pathify "_ingest/pipeline", Utils.__escape(arguments[:id].as(String))

          params = Utils.__validate_and_extract_params arguments, valid_params
          body = arguments[:body]

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
