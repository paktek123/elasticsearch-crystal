module Elasticsearch
  module Helpers
    # :nodoc:
    # Time.monotonic is deprecated since Crystal 1.19 in favour of Time.instant.
    {% if compare_versions(Crystal::VERSION, "1.19.0") >= 0 %}
      alias Instant = Time::Instant

      def self.now : Instant
        Time.instant
      end
    {% else %}
      alias Instant = Time::Span

      def self.now : Instant
        Time.monotonic
      end
    {% end %}

    # :nodoc:
    # Exponential backoff before retry number `attempt` (from 0), capped at `max`.
    def self.backoff(attempt : Int32, initial : Time::Span, max : Time::Span) : Time::Span
      # 2 ** attempt would overflow Int32 for large attempt counts
      return max if attempt >= 30
      span = initial * (1_i64 << attempt)
      span > max ? max : span
    end
  end
end
