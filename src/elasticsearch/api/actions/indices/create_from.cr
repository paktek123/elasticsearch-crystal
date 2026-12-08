module Elasticsearch
  module API
    module Indices
      module Actions
        # Create an index from an existing source index, copying its settings and mappings (8.18+ / 9.x).
        #
        # @example Create an index from another
        #
        #     client.indices.create_from({:source => "old-index", :dest => "new-index", :body => {"settings_override" => {"index.number_of_replicas" => 0}}})
        #
        # @option arguments [String] :source The source index name (*Required*)
        # @option arguments [String] :dest The destination index name (*Required*)
        # @option arguments [Hash] :body Optional `settings_override`, `mappings_override` and `remove_index_blocks`
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/indices-create-index-from-source.html
        #
        def create_from(arguments = {} of Symbol => String)
          if !arguments.has_key?(:source) || !arguments.has_key?(:dest)
            raise ArgumentError.new("Required argument 'source' or 'dest' missing")
          end

          method = arguments.has_key?(:body) ? "PUT" : "POST"
          path = Utils.__pathify "_create_from", Utils.__escape(arguments[:source]), Utils.__escape(arguments[:dest])
          params = {} of String => String
          body = arguments[:body]?

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
