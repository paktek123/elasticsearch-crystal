module Elasticsearch
  module API
    module Inference
      module Actions
        # The services with a `put_<service>` method, named as in elasticsearch-specification.
        PUT_SERVICES = %w(
          ai21 alibabacloud amazonbedrock amazonsagemaker anthropic azureaistudio azureopenai
          cohere contextualai custom deepseek elasticsearch elser fireworksai googleaistudio
          googlevertexai groq hugging_face jinaai llama mistral nvidia openai openshift_ai
          voyageai watsonx
        )

        {% for service in PUT_SERVICES %}
          # Create an inference endpoint for the `{{service.id}}` service
          #
          # Like {#put}, but `task_type` is required. The body is sent as given, so it must
          # name the service itself. Which services and task types exist depends on the
          # Elasticsearch version; the server rejects unknown ones.
          #
          # Note: the body can carry provider credentials (`service_settings`). The client
          # speaks plain HTTP only, so use this over a trusted network or a TLS-terminating proxy.
          #
          # @option arguments [String] :task_type The task type (*Required*)
          # @option arguments [String] :inference_id The inference endpoint ID (*Required*)
          # @option arguments [Hash] :body The endpoint definition: service and service_settings (*Required*)
          # @option arguments [Time] :timeout Explicit operation timeout
          # @see https://www.elastic.co/docs/api/doc/elasticsearch/group/endpoint-inference
          #
          def put_{{service.id}}(arguments = {} of Symbol => String)
            __put_endpoint(arguments, __required_segment(arguments, :task_type), "inference.put_{{service.id}}")
          end
        {% end %}
      end
    end
  end
end
