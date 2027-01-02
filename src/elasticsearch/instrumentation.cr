module Elasticsearch
  # One request made by the transport, as passed to `Instrumentation` hooks.
  # The same object is passed to `before_request` and `after_request`.
  class RequestEvent
    # Name of the API in the Elasticsearch specification, e.g. `"search"` or
    # `"indices.create"`; nil for a direct `perform_request` call without `endpoint:`.
    getter endpoint_name : String?
    getter method : String
    # Request path without the query string, including any path of `:url`.
    getter path : String
    # HTTP status; nil before the request and when no response was received.
    property status : Int32?
    # Cluster and node that sent the final response, as named by its headers; set with
    # `status`, and nil when the response does not name them.
    property cluster_name : String?
    property node_name : String?
    # Node the last attempt was sent to; nil in `before_request` and when no node was tried.
    property host : String?
    property port : Int32?
    # Retries counted in `:max_retries`; 0 when the first attempt is final.
    property retries : Int32 = 0
    # Time spent on the request; nil in `before_request`.
    property duration : Time::Span?
    # The exception the request raised, if any. Stays nil for a `HEAD` request answered
    # with 404, which the `exists` APIs report as `false`.
    property error : Exception?

    def initialize(@endpoint_name, @method, @path)
    end
  end

  # Subclass and pass as the `:instrumentation` setting to observe requests, e.g.
  # to create tracing spans or record metrics. Hooks run in the requesting fiber,
  # and an exception raised by a hook is logged and does not affect the request.
  abstract class Instrumentation
    def before_request(event : RequestEvent) : Nil
    end

    def after_request(event : RequestEvent) : Nil
    end
  end
end
