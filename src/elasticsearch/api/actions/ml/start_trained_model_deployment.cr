module Elasticsearch
  module API
    module ML
      module Actions
        # Start a trained model deployment (needs a trial or platinum license or higher)
        #
        # @option arguments [String] :model_id The model ID (*Required*)
        # @option arguments [Hash] :body Settings such as `adaptive_allocations`
        # @option arguments [String] :cache_size Inference cache size, e.g. "100mb"
        # @option arguments [String] :deployment_id ID of the deployment (defaults to the model ID)
        # @option arguments [Integer] :number_of_allocations Number of model allocations
        # @option arguments [String] :priority Deployment priority: "normal" or "low"
        # @option arguments [Integer] :queue_capacity Number of inference requests that can be queued
        # @option arguments [Integer] :threads_per_allocation Number of threads used by each allocation
        # @option arguments [Time] :timeout Time to wait for the model to deploy
        # @option arguments [String] :wait_for Allocation status to wait for: "starting", "started" or "fully_allocated"
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/group/endpoint-ml-trained-model
        #
        def start_trained_model_deployment(arguments = {} of Symbol => String)
          model_id = Utils.__path_segment(arguments[:model_id]?, "model_id")
          valid_params = [
            :cache_size, :deployment_id, :number_of_allocations, :priority,
            :queue_capacity, :threads_per_allocation, :timeout, :wait_for, :model_id,
          ]
          method = "POST"
          path = Utils.__pathify "_ml/trained_models", model_id, "deployment/_start"
          body = arguments[:body]?
          params = Utils.__validate_and_extract_params arguments.dup, valid_params, [:model_id]

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
