module Elasticsearch
  module API
    module Actions

      # Create or update a stored script or search template.
      #
      # @option arguments [String] :id Script ID (*Required*)
      # @example
      #
      #     client.put_script({:id => "my_template", :body => {"script" => {
      #       "lang" => "mustache",
      #       "source" => {"query" => {"match" => {"title" => "{{q}}"}}}
      #     }}})
      #
      # @option arguments [Hash] :body The script definition (*Required*)
      # @option arguments [String] :context Script context
      # @option arguments [Time] :timeout Explicit operation timeout
      # @option arguments [Time] :master_timeout Specify timeout for connection to master
      #
      # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/modules-scripting.html
      #
      def put_script(arguments={} of Symbol => String)
        if !arguments.has_key?(:id)
          raise ArgumentError.new("Required argument 'id' missing")
        end
        if !arguments.has_key?(:body)
          raise ArgumentError.new("Required argument 'body' missing")
        end

        arguments = arguments.clone
        id        = arguments.delete(:id)

        valid_params = [:context, :timeout, :master_timeout]

        method = "PUT"
        path   = Utils.__pathify "_scripts", Utils.__escape(id.as(String))

        params = Utils.__validate_and_extract_params arguments, valid_params
        body   = arguments[:body]

        perform_request(method, path, params, body).body
      end
    end
  end
end
