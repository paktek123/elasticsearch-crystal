require "json"
require "../transport/limited_body"

module Elasticsearch
  module Helpers
    # A parser for `text/event-stream` (server-sent events) bodies, as returned by
    # the streaming inference APIs.
    module ServerSentEvents
      # The payload that marks the end of the stream. It is not yielded.
      DONE = "[DONE]"

      # Yields the JSON payload and the event type ("message" unless the block has an
      # `event:` field) of each event, as soon as its closing blank line or the end of
      # the stream is read. Multiple `data:` lines are joined with newlines. Comments,
      # other fields and blocks without data are skipped.
      #
      # After `[DONE]` the rest of the stream is read and ignored, so that the
      # connection it comes from can be reused.
      #
      # Raises `JSON::ParseException` when a payload is not JSON, and
      # `ResponseTooLargeError` when a single event has more than `max_size` bytes.
      def self.each(io : IO, max_size : Int32? = nil, &) : Nil
        limited = max_size ? Elasticsearch::Transport::LimitedBody.new(io, max_size) : nil
        io = limited || io
        type = nil.as(String?)
        data = [] of String
        done = false
        loop do
          line = io.gets
          # Elasticsearch writes a byte order mark before every event, not only the first
          line = line.lchop('\uFEFF') if line

          if line && !line.empty?
            field, _, value = line.partition(':')
            case field
            when "data"  then data << value.lchop(' ')
            when "event" then type = value.lchop(' ')
            end
            next
          end

          unless data.empty?
            payload = data.join('\n')
            done ||= payload == DONE
            yield JSON.parse(payload), type || "message" unless done
          end
          break unless line
          limited.try &.reset
          type = nil
          data.clear
        end
      end
    end
  end
end
