module Elasticsearch
  module API
    module Actions
      # Return information and statistics about terms in the fields of a particular document
      #
      # @example Get statistics for an indexed document
      #
      #     client.indices.create index: 'my_index',
      #                           body: {
      #                             mappings: {
      #                               my_type: {
      #                                 properties: {
      #                                   text: {
      #                                     type: 'string',
      #                                     term_vector: 'with_positions_offsets_payloads'
      #                                   }
      #                                 }
      #                               }
      #                             }
      #                           }
      #
      #     client.index index: 'my_index', type: 'my_type', id: '1', body: { text: 'Foo Bar Fox' }
      #
      #     client.termvectors index: 'my_index', type: 'my_type', id: '1'
      #     # => { ..., "term_vectors" => { "text" => { "field_statistics" => { ... }, "terms" => { "bar" => ... } } }
      #
      #
      # @example Get statistics for an arbitrary document
      #
      #     client.termvector index: 'my_index', type: 'my_type',
      #                       body: {
      #                         doc: {
      #                           text: 'Foo Bar Fox'
      #                         }
      #                       }
      #     # => { ..., "term_vectors" => { "text" => { "field_statistics" => { ... }, "terms" => { "bar" => ... } } }
      #
      # @option arguments [String] :index The name of the index (*Required*)
      # @option arguments [String] :type The type of the document (*Required*)
      # @option arguments [String] :id The document ID
      # @option arguments [Hash] :body The request definition
      # @option arguments [Boolean] :term_statistics Whether total term frequency and
      #                                              document frequency should be returned
      # @option arguments [Boolean] :field_statistics Whether document count, sum of document frequencies
      #                                               and sum of total term frequencies should be returned
      # @option arguments [List] :fields A comma-separated list of fields to return
      # @option arguments [Boolean] :offsets Whether term offsets should be returned
      # @option arguments [Boolean] :positions Whether term positions should be returned
      # @option arguments [Boolean] :payloads Whether term payloads should be returned
      # @option arguments [String] :preference Specify the node or shard the operation should be performed on
      #                                        (default: random)
      # @option arguments [String] :realtime Specifies if requests are real-time as opposed to near-real-time
      #                                      (default: true)
      # @option arguments [String] :routing Specific routing value
      # @option arguments [Number] :version Specific document version the request is matched against
      # @option arguments [String] :version_type Specific version type
      #
      # @see http://www.elasticsearch.org/guide/en/elasticsearch/reference/master/docs-termvectors.html
      #
      def termvectors(arguments = {} of Symbol => String)
        Utils.__check_path_arguments(arguments, :index)
        arguments = arguments.dup
        if !arguments.has_key?(:index)
          raise ArgumentError.new("Required argument 'index' missing")
        end

        valid_params = [
          :term_statistics,
          :field_statistics,
          :fields,
          :offsets,
          :positions,
          :payloads,
          :preference,
          :realtime,
          :routing,
          :version,
          :version_type,
        ]

        method = "GET"
        endpoint = arguments.delete(:endpoint) || "_termvectors"

        # ES 8+ has no mapping types: GET <index>/_termvectors[/<id>]
        path = Utils.__pathify Utils.__escape(arguments[:index].as(String)),
          Utils.__escape(endpoint),
          Utils.__escape(arguments[:id]? || "")

        params = Utils.__validate_and_extract_params arguments, valid_params
        if arguments.has_key? :body
          body = arguments[:body]
        else
          body = nil
        end

        perform_request(method, path, params, body).body
      end

      # @deprecated Use the plural version, {#termvectors}
      #
      def termvector(arguments = {} of Symbol => String)
        termvectors(arguments.merge({:endpoint => "_termvector"}))
      end
    end
  end
end
