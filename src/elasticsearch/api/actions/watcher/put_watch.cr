module Elasticsearch
  module API
    module Watcher
      module Actions
        # Create or update a watch
        #
        # @option arguments [String] :id The ID of the watch (*Required*)
        # @option arguments [Hash] :body The watch definition (*Required*)
        # @option arguments [Boolean] :active Whether the watch is active (default: true)
        # @option arguments [Number] :if_primary_term Only update if the watch has this primary term
        # @option arguments [Number] :if_seq_no Only update if the watch has this sequence number
        # @option arguments [Number] :version Explicit version number for concurrency control
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/watcher-api-put-watch.html
        #
        def put_watch(arguments = {} of Symbol => String)
          if !arguments.has_key?(:id) || !arguments.has_key?(:body)
            raise ArgumentError.new("Required argument 'id' or 'body' missing")
          end
          valid_params = [:active, :if_primary_term, :if_seq_no, :version]

          arguments = arguments.dup
          id = Utils.__path_segment(arguments.delete(:id), "id")
          body = arguments.delete(:body)

          method = "PUT"
          path = Utils.__pathify("_watcher", "watch", id)
          params = Utils.__validate_and_extract_params arguments, valid_params

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
