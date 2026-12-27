module Elasticsearch
  module API
    module Actions
      # Create or update a stored script or search template.
      #
      # @example
      #
      #     client.put_script({:id => "my_template", :body => {"script" => {
      #       "lang" => "mustache",
      #       "source" => {"query" => {"match" => {"title" => "{{q}}"}}}
      #     }}})
      #
      # @option arguments [String] :id Script ID (*Required*)
      # @option arguments [Hash] :body The script definition (*Required*)
      # @option arguments [String] :context Script context (part of the path: `PUT /_scripts/{id}/{context}`)
      # @option arguments [Time] :timeout Explicit operation timeout
      # @option arguments [Time] :master_timeout Specify timeout for connection to master
      #
      # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/modules-scripting.html
      #
      def put_script(arguments = {} of Symbol => String)
        Utils.__check_path_arguments(arguments, :id)
        if !arguments.has_key?(:id)
          raise ArgumentError.new("Required argument 'id' missing")
        end
        if !arguments.has_key?(:body)
          raise ArgumentError.new("Required argument 'body' missing")
        end

        arguments = arguments.clone
        id = arguments.delete(:id)
        context = arguments.delete(:context)

        valid_params = [:timeout, :master_timeout]

        method = "PUT"
        path = Utils.__pathify "_scripts", Utils.__path_segment(id.as(String)), context ? Utils.__path_segment(context.as(String)) : ""

        params = Utils.__validate_and_extract_params arguments, valid_params
        body = arguments[:body]

        perform_request(method, path, params, body).body
      end
    end
  end
end
