module Elasticsearch
  module API
    module Actions
      # Delete a stored script or search template.
      #
      # @option arguments [String] :id Script ID (*Required*)
      # @option arguments [Time] :master_timeout Specify timeout for connection to master
      # @option arguments [Time] :timeout Explicit operation timeout
      #
      # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/modules-scripting.html
      #
      def delete_script(arguments = {} of Symbol => String)
        Utils.__check_path_arguments(arguments, :id)
        if !arguments.has_key?(:id)
          raise ArgumentError.new("Required argument 'id' missing")
        end

        arguments = arguments.clone
        id = arguments.delete(:id)

        valid_params = [:master_timeout, :timeout]

        method = "DELETE"
        path = Utils.__pathify "_scripts", Utils.__path_segment(id.as(String))

        params = Utils.__validate_and_extract_params arguments, valid_params
        body = nil

        perform_request(method, path, params, body).body
      end
    end
  end
end
