module Elasticsearch
  module API
    module ML
      module Actions
        # Get model snapshots of an anomaly detection job
        #
        # Sends POST when a body is given, GET otherwise.
        #
        # @option arguments [String] :job_id The job ID (*Required*)
        # @option arguments [String, Array] :snapshot_id A snapshot ID or a list of them (optional; omit for all)
        # @option arguments [Hash] :body The same settings as a request body, with paging under `page` (optional)
        # @option arguments [Boolean] :desc Sort in descending order
        # @option arguments [String] :start Start of the time range
        # @option arguments [String] :end End of the time range
        # @option arguments [Integer] :from Number of snapshots to skip
        # @option arguments [Integer] :size Maximum number of snapshots to return
        # @option arguments [String] :sort Field to sort by
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/group/endpoint-ml-anomaly
        #
        def get_model_snapshots(arguments = {} of Symbol => String)
          job_id = Utils.__path_segment(arguments[:job_id]?, "job_id")
          snapshot_id = arguments.has_key?(:snapshot_id) ? Utils.__name_list(arguments[:snapshot_id]?, "snapshot_id") : ""
          body = arguments[:body]?
          valid_params = [:desc, :end, :from, :size, :sort, :start, :job_id, :snapshot_id]
          method = body.nil? ? "GET" : "POST"
          path = Utils.__pathify "_ml/anomaly_detectors", job_id, "model_snapshots", snapshot_id
          params = Utils.__validate_and_extract_params arguments.dup, valid_params, [:job_id, :snapshot_id]

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
