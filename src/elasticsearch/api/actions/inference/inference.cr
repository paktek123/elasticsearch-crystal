module Elasticsearch
  module API
    module Inference
      module Actions
        # Perform inference on an endpoint
        #
        # @option arguments [String] :inference_id The inference endpoint ID (*Required*)
        # @option arguments [String] :task_type The task type (optional)
        # @option arguments [Hash] :body The request, e.g. {"input" => "text"} (*Required*)
        # @option arguments [Time] :timeout Explicit operation timeout
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/group/endpoint-inference
        #
        def inference(arguments = {} of Symbol => String)
          __perform_inference(arguments, __optional_segment(arguments, :task_type))
        end

        private def __perform_inference(arguments, task_type : String, endpoint : String = "inference.inference")
          inference_id = __required_segment(arguments, :inference_id)
          if !arguments.has_key?(:body)
            raise ArgumentError.new("Required argument 'body' missing")
          end
          valid_params = [
            :timeout, :task_type, :inference_id,
          ]
          method = "POST"
          path = Utils.__pathify "_inference", task_type, inference_id
          body = arguments[:body]
          params = Utils.__validate_and_extract_params arguments, valid_params, [:task_type, :inference_id, :body]

          perform_request(method, path, params, body, endpoint: endpoint).body
        end

        # Path segments are percent-encoded, so `/`, `?` and `#` in an ID cannot change the
        # request path. Required segments must not be blank.
        private def __required_segment(arguments, key : Symbol) : String
          value = arguments[key]?
          if value.nil?
            raise ArgumentError.new("Required argument '#{key}' missing")
          end
          if !value.is_a?(String) || value.blank?
            raise ArgumentError.new("Argument '#{key}' must be a non-blank String")
          end
          __reject_dot_segment(key, value)
          URI.encode_www_form(value, space_to_plus: false)
        end

        # `.` and `..` would be resolved by a proxy that normalizes dot segments.
        private def __reject_dot_segment(key : Symbol, value : String) : Nil
          if value == "." || value == ".."
            raise ArgumentError.new("Argument '#{key}' must not be '.' or '..'")
          end
        end

        private def __optional_segment(arguments, key : Symbol) : String
          value = arguments[key]?
          if value.is_a?(String) && !value.blank?
            __reject_dot_segment(key, value)
            URI.encode_www_form(value, space_to_plus: false)
          else
            ""
          end
        end
      end
    end
  end
end
