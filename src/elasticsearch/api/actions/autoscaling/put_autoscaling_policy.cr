module Elasticsearch
  module API
    module Autoscaling
      module Actions
        # Create or update an autoscaling policy. Designed for use by Elastic Cloud, ECE and ECK;
        # direct use is not supported.
        #
        # @option arguments [String] :name The name of the autoscaling policy (*Required*)
        # @option arguments [Hash] :body The policy: `roles` and `deciders` (*Required*)
        # @option arguments [Time] :master_timeout Period to wait for a connection to the master node
        # @option arguments [Time] :timeout Period to wait for a response
        #
        # @see https://www.elastic.co/docs/deploy-manage/autoscaling
        #
        def put_autoscaling_policy(arguments = {} of Symbol => String)
          if !arguments.has_key?(:name) || !arguments.has_key?(:body)
            raise ArgumentError.new("Required argument 'name' or 'body' missing")
          end
          valid_params = [:master_timeout, :timeout]

          arguments = arguments.dup
          name = arguments.delete(:name)
          body = arguments.delete(:body)

          method = "PUT"
          path = Utils.__pathify("_autoscaling", "policy", Utils.__path_segment(name.as?(String), "name"))
          params = Utils.__validate_and_extract_params arguments, valid_params

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
