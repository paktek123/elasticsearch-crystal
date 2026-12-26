module Elasticsearch
  module API
    module CCR
      module Actions
        # Resume a paused auto-follow pattern
        #
        # @option arguments [String] :name The name of the auto-follow pattern (*Required*)
        # @option arguments [Time] :master_timeout Explicit operation timeout for connection to master node
        #
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/operation/operation-ccr-resume-auto-follow-pattern
        #
        def resume_auto_follow_pattern(arguments = {} of Symbol => String)
          if !arguments.has_key?(:name)
            raise ArgumentError.new("Required argument 'name' missing")
          end
          valid_params = [:master_timeout]

          arguments = arguments.dup
          name = Utils.__path_segment(arguments.delete(:name), "name")

          method = "POST"
          path = Utils.__pathify("_ccr", "auto_follow", name, "resume")
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
